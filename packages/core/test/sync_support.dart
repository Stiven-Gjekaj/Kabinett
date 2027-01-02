import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:kabinett_core/src/noise.dart';
import 'package:kabinett_core/src/record_codec.dart';
import 'package:kabinett_core/src/sync_channel.dart';
import 'package:kabinett_core/src/sync_link.dart';
import 'package:kabinett_core/src/sync_session.dart';
import 'package:sodium/sodium_sumo.dart';

import 'support.dart';

class MemoryKeys implements KeyBox {
  Uint8List? secret;

  @override
  Future<Uint8List?> read() async => secret;

  @override
  Future<void> write(Uint8List secret) async => this.secret = secret;
}

/// Keys in a storage that is locked at the first read.
class LockedKeys extends MemoryKeys {
  bool _isLocked = true;

  @override
  Future<Uint8List?> read() async {
    if (_isLocked) {
      _isLocked = false;
      throw const FileSystemException('The storage is locked');
    }
    return super.read();
  }
}

/// A local discovery that works inside one test.
class TestNet {
  final _here = <String, NearDevice>{};
  final _change = StreamController<void>.broadcast(sync: true);
}

class TestFinder implements Finder {
  TestFinder(this.net, {this.pause = Duration.zero});
  final TestNet net;

  /// The time that a start and a stop need, as on a real device.
  final Duration pause;
  bool get isOn => net._here.containsKey(_name);
  String? _name;

  /// The text that this device shows to the network.
  String get shown => _name ?? '';

  @override
  Stream<List<NearDevice>> get near async* {
    yield net._here.values.toList();
    yield* net._change.stream.map((_) => net._here.values.toList());
  }

  @override
  Future<void> start(String name, int port) async {
    await Future<void>.delayed(pause);
    _name = name;
    net._here[name] = NearDevice(name, const ['127.0.0.1'], port);
    net._change.add(null);
  }

  @override
  Future<void> stop() async {
    await Future<void>.delayed(pause);
    net._here.remove(_name);
    net._change.add(null);
  }
}

const quick = SyncTimes(gather: Duration(milliseconds: 5));

class TestDevice {
  TestDevice._(this.name, this.store, this.photos, this.service, this.keys);

  static Future<TestDevice> start(
    SodiumSumo sodium,
    String name, {
    TestNet? net,
    TestWall? wall,
    Dial? dial,
    SyncTimes times = quick,
    Store? store,
    MemoryKeys? keys,
    Duration pause = Duration.zero,
  }) async {
    store ??= await openStore(wall);
    final folder = await Directory.systemTemp.createTemp('kabinett_sync');
    final photos = PhotoFolder(folder);
    keys ??= MemoryKeys();
    return TestDevice._(
      name,
      store,
      photos,
      SyncService(
        store: store,
        photos: photos,
        sodium: sodium,
        keyBox: keys,
        finder: TestFinder(net ?? TestNet(), pause: pause),
        deviceName: () => name,
        port: 0,
        times: times,
        retry: const Duration(milliseconds: 20),
        dial: dial,
      ),
      keys,
    );
  }

  final String name;
  final Store store;
  final PhotoFolder photos;
  final SyncService service;
  final MemoryKeys keys;

  late final library = Library(store);

  /// Links with the code of [other].
  Future<DeviceIdentity> link(TestDevice other) async {
    final (_, code) = await other.service.openWindow(
      askDigits: (_) async => true,
      hosts: ['127.0.0.1'],
    );
    return service.linkByCode(code, (_) async => true);
  }

  PeerStatus statusOf(TestDevice other) =>
      service.statusOf(other.store.deviceId);

  Future<void> close() async {
    await service.close();
    await store.close();
    await photos.root.delete(recursive: true);
  }
}

/// A device that talks as version 1.0.0 of the app does.
///
/// It sends only the keys of that version and ignores each other key. It does
/// not use the sync session of this version.
class FirstVersion {
  FirstVersion._(this.sodium, this.store, this.net);

  static Future<FirstVersion> start(
    SodiumSumo sodium,
    TestNet net,
    TestWall wall,
  ) async => FirstVersion._(sodium, await openStore(wall), net);

  final SodiumSumo sodium;
  final Store store;
  final TestNet net;
  late final keys = NoiseKeys.generate(sodium);
  final seen = <SyncMessage>[];

  /// The last row that this device has from the other one.
  int received = 0;
  String? _database;
  String? _other;
  SyncChannel? _channel;
  ServerSocket? _server;

  Future<void> link(TestDevice other) async {
    final (_, code) = await other.service.openWindow(
      askDigits: (_) async => true,
      hosts: ['127.0.0.1'],
    );
    final channel = await _reach(code.port);
    await linkWithCode(
      channel,
      code,
      DeviceIdentity(
        device: store.deviceId,
        name: 'First',
        key: keyText(keys.public),
      ),
      ask: (_) async => true,
      save: (identity) async => _other = identity.device,
    );
    channel.close();
  }

  Future<SyncChannel> _reach(int port) async => SyncChannel.connect(
    sodium,
    await dialSocket('127.0.0.1', port),
    keys,
    accept: (_) => true,
  );

  SyncMessage get _hello => SyncMessage(MessageKind.hello, {
    'mode': 'sync',
    'protocol': 1,
    'data': 1,
    'device': store.deviceId,
    'name': 'First',
    'database': store.databaseId,
    'last': store.lastSeq,
    'wall': store.clock.wallMillis,
  });

  /// Connects to the other device, and gets all that it has.
  Future<void> connect(TestDevice other) async {
    final channel = _channel = await _reach(other.service.listeningPort!);
    await channel.send(_hello);
    _begin(channel, await channel.expect(MessageKind.hello));
  }

  /// Waits for the other device, which finds this one on the network.
  Future<void> listen() async {
    final server = _server = await ServerSocket.bind('127.0.0.1', 0);
    final ready = Completer<void>();
    server.listen((socket) async {
      try {
        final channel = await SyncChannel.answer(
          sodium,
          SocketLink(socket),
          keys,
        );
        final hello = await channel.expect(MessageKind.hello);
        _channel = channel;
        await channel.send(_hello);
        _begin(channel, hello);
        if (!ready.isCompleted) ready.complete();
      } on SyncException {
        // The next connection can work.
      }
    });
    net._here['first'] = NearDevice('first', const ['127.0.0.1'], server.port);
    net._change.add(null);
    await ready.future;
  }

  void _begin(SyncChannel channel, SyncMessage hello) {
    final database = hello.text('database');
    if (_database != database || received > hello.integer('last')) received = 0;
    _database = database;
    unawaited(_run(channel).then((_) {}, onError: (_) {}));
  }

  Future<void> _run(SyncChannel channel) async {
    var waits = true;
    Future<void> pull() =>
        channel.send(SyncMessage(MessageKind.pull, {'after': received}));
    await pull();
    for (;;) {
      final message = await channel.receive();
      if (message == null) return;
      seen.add(message);
      switch (message.kind) {
        case MessageKind.pull:
          final rows = await store.readSince(
            message.integer('after'),
            exceptFrom: _other,
          );
          await channel.send(
            SyncMessage(MessageKind.batch, {
              'records': [for (final patch in rows.patches) patchToJson(patch)],
              'purges': [
                for (final mark in rows.purges) [mark.id, '${mark.stamp}'],
              ],
              'last': rows.last,
            }),
          );
        case MessageKind.batch:
          final last = message.integer('last');
          if (last < received) return channel.refuse(SyncStop.damaged);
          waits = last != received;
          if (!waits) break;
          await store.merge(
            [
              for (final each in message.json['records']! as List)
                patchFromJson(each, 'sync'),
            ],
            [
              for (final each in message.json['purges']! as List)
                purgeFromJson(each, 'sync'),
            ],
            origin: _other,
          );
          received = last;
          await pull();
        case MessageKind.changed:
          if (!waits) await pull();
          waits = true;
        default:
          break;
      }
    }
  }

  /// Writes as a person does, and tells the other device.
  Future<void> add(String collection, String name) async {
    await addThing(store, collection, {'name': name});
    await _channel!.send(const SyncMessage(MessageKind.changed));
  }

  void disconnect() => _channel?.close();

  Future<void> close() async {
    disconnect();
    await _server?.close();
    await store.close();
  }
}

/// Waits until [test] is true. A test never waits a fixed time.
Future<void> until(
  FutureOr<bool> Function() test, {
  Duration limit = const Duration(seconds: 20),
  String Function()? describe,
}) async {
  final watch = Stopwatch()..start();
  while (!await test()) {
    if (watch.elapsed > limit) {
      throw TimeoutException(describe?.call() ?? 'The state did not come');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<bool> haveSame(Iterable<TestDevice> devices) async {
  final prints = {
    for (final device in devices) await device.store.fingerprint(),
  };
  return prints.length == 1;
}

/// Keeps all bytes, and can cut or change them.
class SpyLink implements ByteLink {
  SpyLink(this.inner, {this.cutAfter, this.change});
  final ByteLink inner;

  /// Ends the connection after this number of bytes.
  final int? cutAfter;
  final Uint8List Function(Uint8List bytes)? change;
  final seen = BytesBuilder();
  int _count = 0;

  void _note(Uint8List bytes) {
    seen.add(bytes);
    _count += bytes.length;
    final cut = cutAfter;
    if (cut != null && _count >= cut) inner.close();
  }

  @override
  Stream<Uint8List> get input => inner.input.map((bytes) {
    _note(bytes);
    return bytes;
  });

  @override
  Future<void> send(Uint8List bytes) {
    final out = change?.call(bytes) ?? bytes;
    _note(out);
    return inner.send(out);
  }

  @override
  void close() => inner.close();
}

Future<ByteLink> dialSocket(String host, int port) async =>
    SocketLink(await Socket.connect(host, port));
