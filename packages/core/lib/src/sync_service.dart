import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:sodium/sodium_sumo.dart';

import 'database.dart';
import 'noise.dart';
import 'photos.dart';
import 'store.dart';
import 'sync_channel.dart';
import 'sync_link.dart';
import 'sync_session.dart';

/// The port that the app tries first, so that a person can type an address.
const syncPort = 47820;
const syncServiceType = '_kabinett._tcp';
const _maxHandshakes = 8;

/// The longest wait of a close for work that still runs.
const _closeTime = Duration(seconds: 2);

/// Keeps the secret key of this device in the secure storage.
abstract interface class KeyBox {
  Future<Uint8List?> read();
  Future<void> write(Uint8List secret);
}

/// A device on the network. [name] is random and says nothing about a person.
class NearDevice {
  const NearDevice(this.name, this.hosts, this.port);
  final String name;
  final List<String> hosts;
  final int port;
}

/// Finds devices on the network, and shows this device to them.
abstract interface class Finder {
  Stream<List<NearDevice>> get near;
  Future<void> start(String name, int port);
  Future<void> stop();
}

/// Opens a connection. A test can use its own network.
typedef Dial = Future<ByteLink> Function(String host, int port);

enum PeerPhase { away, syncing, synced, stopped }

class PeerStatus {
  const PeerStatus(this.phase, {this.stop, this.photosLeft = 0});
  final PeerPhase phase;

  /// The reason, if the user must do something.
  final SyncStop? stop;
  final int photosLeft;
}

/// Connects this device with its linked devices.
class SyncService {
  SyncService({
    required this.store,
    required this.photos,
    required this.sodium,
    required this.keyBox,
    required this.finder,
    required this.deviceName,
    this.times = const SyncTimes(),
    this.retry = const Duration(seconds: 5),
    this.port = syncPort,
    this.onPhoto,
    Dial? dial,
  }) : _dial = dial ?? _dialSocket;

  final Store store;
  final PhotoFolder photos;
  final SodiumSumo sodium;
  final KeyBox keyBox;
  final Finder finder;
  final String Function() deviceName;
  final SyncTimes times;

  /// The first wait before a new try. It grows up to one minute.
  final Duration retry;
  final int port;
  final void Function(String hash)? onPhoto;
  final Dial _dial;

  NoiseKeys? _keys;

  /// The removed devices that already caused a new key.
  final _renewedFor = <String>{};
  ServerSocket? _server;
  StreamSubscription<void>? _serving;
  StreamSubscription<void>? _finding;
  Timer? _tick;
  LinkWindow? _window;
  bool _running = false;

  /// The connections that did not say hello yet, the oldest one first.
  final _handshakes = <ByteLink>[];
  List<NearDevice> _near = const [];

  /// The random name of this device on the network.
  final String nearName = [
    for (var i = 0; i < 8; i++)
      'abcdefghjkmnpqrstuvwxyz23456789'[Random.secure().nextInt(31)],
  ].join();

  final _sessions = <String, _Live>{};
  final _status = <String, PeerStatus>{};
  final _tries = <String, _Tries>{};
  final PhotoClaims _claims = {};
  final _changes = StreamController<void>.broadcast();

  /// Fires after each change of a status or of the devices nearby.
  Stream<void> get changes => _changes.stream;
  bool get isRunning => _running;
  int? get listeningPort => _server?.port;
  LinkWindow? get window => (_window?.isOpen ?? false) ? _window : null;
  List<NearDevice> get near => [
    for (final device in _near)
      if (device.name != nearName) device,
  ];

  /// Another device said that a person removed this one, and there is no new
  /// link since then. The list of devices does not show it.
  bool wasRemoved = false;

  PeerStatus statusOf(String device) =>
      _status[device] ?? const PeerStatus(PeerPhase.away);

  static Future<ByteLink> _dialSocket(String host, int port) async =>
      SocketLink(
        await Socket.connect(host, port, timeout: const Duration(seconds: 5)),
      );

  void _tell() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<List<PeerRow>> peers() => store.db.select(store.db.peers).get();

  Future<NoiseKeys> _ownKeys() async {
    final known = _keys;
    if (known != null) return known;
    final saved = await keyBox.read();
    if (saved != null && saved.length == 32) {
      return _keys = NoiseKeys.fromSecret(sodium, saved);
    }
    return _newKeys();
  }

  Future<NoiseKeys> _newKeys() async {
    final fresh = NoiseKeys.generate(sodium);
    await keyBox.write(fresh.secret);
    return _keys = fresh;
  }

  Future<DeviceIdentity> _me() async => DeviceIdentity(
    device: store.deviceId,
    name: deviceName(),
    key: keyText((await _ownKeys()).public),
  );

  Future<void> _lastSwitch = Future.value();

  /// Starts and stops in the order of the calls. Each one waits for the one
  /// before it.
  Future<void> _switch(Future<void> Function() step) {
    final next = _lastSwitch.then((_) => step());
    _lastSwitch = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Starts to listen and to look for the linked devices.
  Future<void> start() => _switch(() async {
    if (_running) return;
    try {
      await _start();
    } on Object {
      await _stop();
      rethrow;
    }
  });

  Future<void> _start() async {
    await _ownKeys();
    ServerSocket server;
    try {
      server = await ServerSocket.bind(InternetAddress.anyIPv6, port);
    } on SocketException {
      // Another program has the port, or the device has no IPv6.
      try {
        server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
      } on SocketException {
        server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      }
    }
    _running = true;
    _server = server;
    _serving = server.listen(
      (socket) => _spawn(answer(SocketLink(socket))),
      onError: (_) {},
    );
    _finding = finder.near.listen((devices) {
      _near = devices;
      _tell();
      _spawn(_connectAll());
    });
    try {
      await finder.start(nearName, server.port);
    } on Exception {
      // A person can type an address without the discovery.
    }
    _tick = Timer.periodic(retry, (_) => _spawn(_connectAll()));
    _spawn(_connectAll());
    _tell();
  }

  /// Stops all connections, for example when the app goes to the background.
  Future<void> stop() => _switch(() async {
    if (_running) await _stop();
  });

  Future<void> _stop() async {
    _running = false;
    _tick?.cancel();
    _window?.close();
    await _finding?.cancel();
    await _serving?.cancel();
    await _server?.close();
    _server = null;
    _near = const [];
    try {
      await finder.stop();
    } on Exception {
      // It did not start.
    }
    final open = _sessions.values.toList();
    for (final live in open) {
      live.session.stop();
    }
    await Future.wait([for (final live in open) live.ended.future]);
    _tell();
  }

  /// Stops for good. After this, nothing here uses the database, so the caller
  /// can close it.
  Future<void> close() async {
    await stop();
    for (final link in _handshakes.toList()) {
      link.close();
    }
    final wait = Stopwatch()..start();
    while (_tasks.isNotEmpty && wait.elapsed < _closeTime) {
      await Future.any([
        Future.wait(_tasks.toList()),
        // A person can still look at a question, or an address is slow.
        Future<void>.delayed(_closeTime - wait.elapsed),
      ]);
    }
    await _changes.close();
  }

  /// The work that nobody waits for, except [close].
  final _tasks = <Future<void>>{};

  void _spawn(Future<void> task) {
    final end = task.then<void>((_) {}, onError: (_) {});
    _tasks.add(end);
    unawaited(end.then((_) => _tasks.remove(end)));
    // An error that nobody expects still comes out.
    unawaited(task.whenComplete(() {}));
  }

  /// The addresses of this device on the local network.
  static Future<List<String>> localHosts() async {
    final found = <String>[];
    for (final interface in await NetworkInterface.list()) {
      for (final address in interface.addresses) {
        if (address.isLoopback || address.isLinkLocal) continue;
        if (isLocalAddress(address.address)) found.add(address.address);
      }
    }
    // An address with four numbers is easier to type.
    found.sort((a, b) => (a.contains(':') ? 1 : 0) - (b.contains(':') ? 1 : 0));
    return found.take(8).toList();
  }

  // -------------------------------------------------------------------------
  // Linking
  // -------------------------------------------------------------------------

  /// Lets one new device link in the next two minutes.
  Future<(LinkWindow, LinkCode)> openWindow({
    required AskDigits askDigits,
    void Function(DeviceIdentity other)? onLinked,
    Duration time = linkTime,
    List<String>? hosts,
  }) async {
    await start();
    final port = _server?.port;
    // The app can go to the background at this moment.
    if (port == null) throw const SyncException(SyncStop.lost);
    _window?.close();
    final window = _window = LinkWindow(
      askDigits: askDigits,
      onLinked: onLinked,
      time: time,
    );
    unawaited(window.closed.then((_) => _tell()));
    _tell();
    return (
      window,
      LinkCode(
        key: (await _ownKeys()).public,
        secret: window.secret,
        hosts: hosts ?? await localHosts(),
        port: port,
      ),
    );
  }

  /// Links with the device that shows [code].
  Future<DeviceIdentity> linkByCode(LinkCode code, AskName ask) => _link(
    code.hosts,
    code.port,
    (key) => keyText(key) == keyText(code.key),
    isKnown: true,
    (channel, me) => linkWithCode(
      channel,
      code,
      me,
      ask: ask,
      save: (other) => _save(other, code.hosts, code.port),
    ),
  );

  /// Links with a device in the list, or with an address that a person typed.
  Future<DeviceIdentity> linkByDigits(
    List<String> hosts,
    int port,
    AskDigits ask,
  ) => _link(
    hosts,
    port,
    (_) => true,
    isKnown: false,
    (channel, me) => linkWithDigits(
      channel,
      me,
      ask: ask,
      save: (other) => _save(other, hosts, port),
    ),
  );

  Future<DeviceIdentity> _link(
    List<String> hosts,
    int port,
    bool Function(Uint8List key) accept,
    Future<DeviceIdentity> Function(SyncChannel channel, DeviceIdentity me)
    steps, {
    required bool isKnown,
  }) async {
    await start();
    if (!hosts.every(isLocalAddress)) {
      throw const SyncException(SyncStop.linkWrong, 'address');
    }
    final link = await _reach(hosts, port);
    if (link == null) throw const SyncException(SyncStop.lost);
    final channel = await SyncChannel.connect(
      sodium,
      link,
      await _ownKeys(),
      accept: accept,
    );
    try {
      if (await _isRemoved(keyText(channel.remoteKey))) {
        // The other device hears it, makes a new key, and can link again.
        await channel.refuse(SyncStop.removed);
        throw const SyncException(SyncStop.removedHere);
      }
      final other = await steps(channel, await _me());
      _tries.clear();
      _spawn(_connectAll());
      return other;
    } on SyncException catch (error) {
      if (error.stop == SyncStop.removed) {
        // A code shows that this is the device that the person selected.
        // Without a code, only the link to that device goes away.
        isKnown
            ? await _forgetAll()
            : await _forget(channel.remoteKey, isLinking: true);
      }
      rethrow;
    } finally {
      channel.close();
    }
  }

  /// Tries each address of a device, and gives the first connection.
  Future<ByteLink?> _reach(List<String> hosts, int port) async {
    if (hosts.isEmpty) return null;
    final first = Completer<ByteLink?>();
    var left = hosts.length;
    for (final host in hosts) {
      unawaited(() async {
        ByteLink? link;
        try {
          link = await _dial(host, port);
        } on Object {
          // The next address can work.
        }
        if (link != null) {
          first.isCompleted ? link.close() : first.complete(link);
        }
        if (--left == 0 && !first.isCompleted) first.complete(null);
      }());
    }
    return first.future;
  }

  Future<void> _save(
    DeviceIdentity other, [
    List<String> hosts = const [],
    int port = 0,
  ]) async {
    final db = store.db;
    if (await _isRemoved(other.key)) {
      throw const SyncException(SyncStop.removedHere);
    }
    final me = await _me();
    // A connection of the old link would write its old count into the new one.
    final old = _sessions[other.device];
    old?.session.stop();
    await old?.ended.future;
    await db.transaction(() async {
      // The same key or the same device cannot be there two times.
      await (db.delete(db.peers)..where(
            (p) =>
                p.publicKey.equals(other.key) | p.device.equals(other.device),
          ))
          .go();
      await db
          .into(db.peers)
          .insert(
            PeersCompanion.insert(
              device: other.device,
              name: other.name,
              publicKey: other.key,
              address: Value(hosts.isEmpty ? null : _join(hosts, port)),
            ),
          );
      // The two devices can know each other from a time before, and one of them
      // can have an old copy of its database.
      final notes = PeerNotes(db, other.device);
      await notes.setGiven(null);
      await notes.setNeedsWhole(true);
      await store.write([
        for (final each in [me, other])
          Edit(RecordKind.device, each.recordId, {'name': each.name}),
      ]);
    });
    _status.remove(other.device);
    wasRemoved = false;
    _tell();
  }

  static String _join(List<String> hosts, int port) =>
      '$port ${hosts.join(' ')}';

  static (List<String>, int) _split(String address) {
    final parts = address.split(' ');
    return (parts.sublist(1), int.tryParse(parts.first) ?? 0);
  }

  Future<bool> _isRemoved(String key) async {
    final db = store.db;
    final row = await (db.select(
      db.devices,
    )..where((d) => d.id.equals(deviceRecordId(key)))).getSingleOrNull();
    return row?.removed ?? false;
  }

  /// Removes a linked device. The other devices hear this at their next sync.
  Future<void> remove(String device) async {
    final db = store.db;
    final row = await (db.select(
      db.peers,
    )..where((p) => p.device.equals(device))).getSingleOrNull();
    if (row == null) return;
    await store.write([
      Edit(RecordKind.device, deviceRecordId(row.publicKey), {
        'name': row.name,
        'removed': true,
      }),
    ]);
    await _dropRemoved();
  }

  /// Ends each link to a device that a person removed on any device.
  Future<void> _dropRemoved() async {
    final db = store.db;
    for (final peer in await peers()) {
      if (!await _isRemoved(peer.publicKey)) continue;
      final live = _sessions[peer.device];
      if (live != null) {
        await live.session.channel.refuse(SyncStop.removed);
        live.session.stop();
      }
      await (db.delete(
        db.peers,
      )..where((p) => p.device.equals(peer.device))).go();
      _status.remove(peer.device);
      _tell();
    }
  }

  /// Forgets the link to a device that says that this device is removed.
  ///
  /// The other links stay. Each of those devices says it too if it is true.
  /// Without a link, a new key makes a new link possible.
  Future<void> _forget(Uint8List key, {bool isLinking = false}) async {
    final peer = await _peerWith(key);
    final db = store.db;
    final count = await (db.delete(
      db.peers,
    )..where((p) => p.publicKey.equals(keyText(key)))).go();
    // Two connections can say it at the same time. The second one must not
    // change the new key again.
    if (count == 0 && !isLinking) return;
    if (count > 0) wasRemoved = true;
    if (peer != null) {
      _sessions[peer.device]?.session.stop();
      _status.remove(peer.device);
    }
    if ((await peers()).isEmpty) return _forgetAll();
    _tell();
  }

  /// Forgets all links and makes a new key.
  Future<void> _forgetAll() async {
    final db = store.db;
    await db.delete(db.peers).go();
    // The code in the window has the old key.
    _window?.close();
    for (final live in _sessions.values.toList()) {
      live.session.stop();
    }
    _status.clear();
    await _newKeys();
    _tell();
  }

  // -------------------------------------------------------------------------
  // Connections
  // -------------------------------------------------------------------------

  /// Makes room for a new connection. It closes the oldest one of the address
  /// that has the most.
  void _dropHandshake() {
    final byAddress = <String, List<ByteLink>>{};
    for (final link in _handshakes) {
      final from = link is SocketLink ? link.from : '';
      (byAddress[from] ??= []).add(link);
    }
    final most = byAddress.values.reduce((a, b) => b.length > a.length ? b : a);
    _handshakes.remove(most.first);
    most.first.close();
  }

  /// Answers a device that connects.
  Future<void> answer(ByteLink link) async {
    if (!_running) return link.close();
    if (_handshakes.length >= _maxHandshakes) _dropHandshake();
    _handshakes.add(link);
    final SyncChannel channel;
    final SyncMessage hello;
    SyncChannel? shaken;
    NoiseKeys? keys;
    try {
      keys = await _ownKeys();
      channel = shaken = await SyncChannel.answer(sodium, link, keys);
      hello = await channel.expect(MessageKind.hello);
    } on SyncException catch (error) {
      link.close();
      if (shaken != null && error.stop == SyncStop.removed) {
        // Two devices can remove each other. Then none of them has a link, and
        // only a new key makes a new one possible. One new key is sufficient,
        // because the other device also needs one.
        final key = keyText(shaken.remoteKey);
        final isMutual =
            await _isRemoved(key) &&
            identical(keys, _keys) &&
            _renewedFor.add(key);
        await _forget(shaken.remoteKey, isLinking: isMutual);
      }
      return;
    } finally {
      _handshakes.remove(link);
    }
    try {
      if (hello.json['mode'] == 'link') {
        checkHello(hello, store);
        if (await _isRemoved(keyText(channel.remoteKey))) {
          throw const SyncException(SyncStop.removed);
        }
        await answerLink(channel, hello, await _me(), window, save: _save);
        // The other side reads the last message before the end.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return;
      }
      final peer = await _peerWith(channel.remoteKey);
      if (peer == null) {
        throw SyncException(
          await _isRemoved(keyText(channel.remoteKey))
              ? SyncStop.removed
              : SyncStop.notLinked,
        );
      }
      checkHello(hello, store);
      await channel.send(syncHello(store, deviceName(), peer));
      await _live(channel, peer, hello, dialed: false);
    } on SyncException catch (error) {
      _show(await _peerWith(channel.remoteKey), error);
      if (!channel.isClosed) await channel.refuse(error.stop);
    } finally {
      channel.close();
    }
  }

  Future<PeerRow?> _peerWith(Uint8List key) {
    final db = store.db;
    return (db.select(
      db.peers,
    )..where((p) => p.publicKey.equals(keyText(key)))).getSingleOrNull();
  }

  bool _connecting = false;

  /// Tries each device nearby and each saved address, until all linked devices
  /// have a connection.
  Future<void> _connectAll() async {
    if (!_running || _connecting) return;
    _connecting = true;
    try {
      final waiting = [
        for (final peer in await peers())
          if (!_sessions.containsKey(peer.device)) peer,
      ];
      if (waiting.isEmpty) return;
      final targets = <String, (List<String>, int)>{
        for (final device in near)
          _join(device.hosts, device.port): (device.hosts, device.port),
        for (final peer in waiting)
          if (peer.address case final String address) address: _split(address),
      };
      await Future.wait([
        for (final MapEntry(:key, value: (hosts, port)) in targets.entries)
          if ((_tries[key] ??= _Tries(retry)).isDue) _try(key, hosts, port),
      ]);
    } finally {
      _connecting = false;
    }
  }

  Future<void> _try(String key, List<String> hosts, int port) async {
    final tries = _tries[key]!..begin();
    if (!hosts.every(isLocalAddress)) return;
    final link = await _reach(hosts, port);
    if (link == null) return;
    PeerRow? peer;
    try {
      final known = {for (final row in await peers()) row.publicKey: row};
      final channel = await SyncChannel.connect(
        sodium,
        link,
        await _ownKeys(),
        accept: (key) {
          peer = known[keyText(key)];
          return peer != null && !_sessions.containsKey(peer!.device);
        },
      );
      // The row can be newer than the one that the search started with.
      peer = await _peerWith(channel.remoteKey) ?? peer;
      await channel.send(syncHello(store, deviceName(), peer));
      final hello = await channel.expect(MessageKind.hello);
      checkHello(hello, store);
      final db = store.db;
      await (db.update(db.peers)..where((p) => p.device.equals(peer!.device)))
          .write(PeersCompanion(address: Value(_join(hosts, port))));
      tries.reset();
      // The connection lives on. The search for the others does not wait.
      _spawn(
        _live(channel, peer!, hello, dialed: true)
            .then((_) {}, onError: (Object error) => _show(peer, error))
            .whenComplete(channel.close),
      );
    } on SyncException catch (error) {
      link.close();
      if (peer == null || _sessions.containsKey(peer!.device)) return;
      if (error.stop == SyncStop.removed) {
        return _forget(base64Url.decode(peer!.publicKey));
      }
      _show(peer, error);
    }
  }

  void _show(PeerRow? peer, Object error) {
    if (peer == null) return;
    final stop = asSyncException(error).stop;
    if (_sessions.containsKey(peer.device)) return;
    _status[peer.device] = stop == SyncStop.lost
        ? const PeerStatus(PeerPhase.away)
        : PeerStatus(PeerPhase.stopped, stop: stop);
    _tell();
  }

  Future<void> _live(
    SyncChannel channel,
    PeerRow peer,
    SyncMessage hello, {
    required bool dialed,
  }) async {
    if (hello.text('device') != peer.device) {
      throw const SyncException(SyncStop.damaged, 'device');
    }
    // Two devices can connect to each other at the same time. Both keep the
    // connection that the device with the smaller key made.
    final mine = keyText((await _ownKeys()).public);
    final isFirst = dialed == (mine.compareTo(peer.publicKey) < 0);
    while (_sessions[peer.device] != null) {
      final old = _sessions[peer.device]!;
      if (old.isFirst && !isFirst && !old.session.channel.isClosed) {
        throw const SyncException(SyncStop.lost);
      }
      old.session.stop();
      await old.ended.future;
    }
    if (!_running) throw const SyncException(SyncStop.lost);
    // The two clocks agree now, so this one is correct again.
    if (store.clock.isAhead) await store.repairFutureStamps();
    final session = SyncSession(
      store: store,
      photos: photos,
      channel: channel,
      peer: peer.device,
      hello: hello,
      claims: _claims,
      times: times,
      onProgress: (progress) {
        _status[peer.device] = PeerStatus(
          progress.isDone ? PeerPhase.synced : PeerPhase.syncing,
          photosLeft: progress.photosLeft,
        );
        _tell();
      },
      onMerged: () => _spawn(_dropRemoved()),
      onPhoto: (hash) {
        onPhoto?.call(hash);
        for (final other in _sessions.entries) {
          if (other.key != peer.device) other.value.session.tellChanged();
        }
      },
    );
    final live = _Live(session, isFirst);
    _sessions[peer.device] = live;
    _status[peer.device] = const PeerStatus(PeerPhase.syncing);
    _tell();
    Object? reason;
    try {
      // Each end, also a failed write, must come to the code below. A stop
      // waits for it.
      final name = hello.text('name');
      if (name != null && name.isNotEmpty && name != peer.name) {
        final db = store.db;
        await (db.update(db.peers)..where((p) => p.device.equals(peer.device)))
            .write(PeersCompanion(name: Value(name)));
      }
      await session.run();
    } on SyncException catch (error) {
      reason = error;
    } finally {
      if (_sessions[peer.device] == live) _sessions.remove(peer.device);
      live.ended.complete();
    }
    if (reason is SyncException && reason.stop == SyncStop.removed) {
      return _forget(channel.remoteKey);
    }
    _show(peer, reason ?? const SyncException(SyncStop.lost));
  }
}

class _Live {
  _Live(this.session, this.isFirst);
  final SyncSession session;
  final bool isFirst;
  final ended = Completer<void>();
}

/// The wait between two tries of one address.
class _Tries {
  _Tries(this.first);
  final Duration first;
  final _since = Stopwatch();
  int _count = 0;

  bool get isDue {
    if (_count == 0) return true;
    final wait = first * (1 << min(_count - 1, 6));
    const most = Duration(minutes: 1);
    return _since.elapsed >= (wait < most ? wait : most);
  }

  void begin() {
    _count++;
    _since
      ..reset()
      ..start();
  }

  void reset() => _count = 0;
}
