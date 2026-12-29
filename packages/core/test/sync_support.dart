import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:kabinett_core/src/sync_channel.dart';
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

/// A local discovery that works inside one test.
class TestNet {
  final _here = <String, NearDevice>{};
  final _change = StreamController<void>.broadcast(sync: true);
}

class TestFinder implements Finder {
  TestFinder(this.net);
  final TestNet net;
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
    _name = name;
    net._here[name] = NearDevice(name, const ['127.0.0.1'], port);
    net._change.add(null);
  }

  @override
  Future<void> stop() async {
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
  }) async {
    final store = await openStore(wall);
    final folder = await Directory.systemTemp.createTemp('kabinett_sync');
    final photos = PhotoFolder(folder);
    final keys = MemoryKeys();
    return TestDevice._(
      name,
      store,
      photos,
      SyncService(
        store: store,
        photos: photos,
        sodium: sodium,
        keyBox: keys,
        finder: TestFinder(net ?? TestNet()),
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
