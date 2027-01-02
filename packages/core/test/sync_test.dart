import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:image/image.dart' as img;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:kabinett_core/src/noise.dart';
import 'package:kabinett_core/src/sync_channel.dart';
import 'package:kabinett_core/src/sync_link.dart';
import 'package:kabinett_core/src/sync_session.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:test/test.dart';

import 'support.dart';
import 'sync_support.dart';

Matcher stops(SyncStop stop) =>
    throwsA(isA<SyncException>().having((e) => e.stop, 'stop', stop));

Uint8List picture(int seed, {int side = 600}) {
  final random = Random(seed);
  final image = img.Image(width: side, height: side);
  for (final pixel in image) {
    pixel.setRgb(random.nextInt(256), random.nextInt(256), seed % 256);
  }
  return img.encodePng(image);
}

void main() {
  late SodiumSumo sodium;
  setUpAll(() async => sodium = await SodiumSumoInit.init());

  late TestNet net;
  late TestWall wall;
  final open = <TestDevice>[];

  Future<TestDevice> device(
    String name, {
    TestWall? clock,
    Dial? dial,
    bool alone = false,
  }) async {
    final made = await TestDevice.start(
      sodium,
      name,
      net: alone ? null : net,
      wall: clock ?? wall,
      dial: dial,
    );
    open.add(made);
    return made;
  }

  setUp(() {
    net = TestNet();
    wall = TestWall();
  });
  Future<void> closeAll() async {
    for (final each in open) {
      await each.close();
    }
    open.clear();
  }

  tearDown(closeAll);

  Future<void> synced(TestDevice a, TestDevice b) => until(
    () async =>
        a.statusOf(b).phase == PeerPhase.synced &&
        b.statusOf(a).phase == PeerPhase.synced &&
        await haveSame([a, b]),
    describe: () =>
        '${a.name}: ${a.statusOf(b).phase} ${a.statusOf(b).stop}, '
        '${b.name}: ${b.statusOf(a).phase} ${b.statusOf(a).stop}',
  );

  group('Linking', () {
    test('a code links two devices, and their data goes across', () async {
      final a = await device('Phone');
      final b = await device('Computer');
      final collection = await addCollection(a.store);
      await addThing(a.store, collection, {'name': 'From A'});
      final other = await b.link(a);
      expect(other.name, 'Phone');
      await synced(a, b);
      expect((await a.service.peers()).single.name, 'Computer');
      expect((await b.service.peers()).single.name, 'Phone');

      // The next change goes across by itself, in the two directions.
      await addThing(b.store, collection, {'name': 'From B'});
      await synced(a, b);
      final titles = await a.store.db.select(a.store.db.things).get();
      expect(titles.map((t) => t.title), unorderedEquals(['From A', 'From B']));
    });

    test('a new link of connected devices brings a lost item', () async {
      final a = await device('A', alone: true);
      final b = await device('B', alone: true);
      final collection = await addCollection(a.store);
      await b.link(a);
      await synced(a, b);
      await b.service.stop();
      await until(() => a.statusOf(b).phase == PeerPhase.away);
      await addThing(a.store, collection, {'name': 'Lost'});
      // B counts a row that it does not have. Version 1.0.0 can do this.
      await PeerNotes(a.store.db, b.store.deviceId).setGiven(null);
      await b.store.db.customStatement('UPDATE peers SET received = ?', [
        a.store.lastSeq,
      ]);
      await b.service.start();
      bool isSynced() =>
          a.statusOf(b).phase == PeerPhase.synced &&
          b.statusOf(a).phase == PeerPhase.synced;
      await until(isSynced);
      expect(await b.store.db.select(b.store.db.things).get(), isEmpty);

      await b.link(a);
      await synced(a, b);
      final things = await b.store.db.select(b.store.db.things).get();
      expect(things.single.title, 'Lost');
    });

    test('six digits link two devices when both people say yes', () async {
      final a = await device('A');
      final b = await device('B');
      final digits = <String>[];
      await a.service.openWindow(
        askDigits: (d) async {
          digits.add(d);
          return true;
        },
      );
      await b.service.linkByDigits(['127.0.0.1'], a.service.listeningPort!, (
        d,
      ) async {
        digits.add(d);
        return true;
      });
      expect(digits, hasLength(2));
      expect(digits.toSet(), hasLength(1));
      expect(digits.first, matches(RegExp(r'^\d{6}$')));
      await synced(a, b);
    });

    test('a no on one of the two sides links nothing', () async {
      final a = await device('A');
      final b = await device('B');
      for (final (first, second) in [(true, false), (false, true)]) {
        await a.service.openWindow(askDigits: (_) async => first);
        await expectLater(
          b.service.linkByDigits(
            ['127.0.0.1'],
            a.service.listeningPort!,
            (_) async => second,
          ),
          stops(SyncStop.linkDeclined),
        );
        a.service.window?.close();
      }
      final (_, code) = await a.service.openWindow(
        askDigits: (_) async => true,
        hosts: ['127.0.0.1'],
      );
      await expectLater(
        b.service.linkByCode(code, (_) async => false),
        stops(SyncStop.linkDeclined),
      );
      expect(await a.service.peers(), isEmpty);
      expect(await b.service.peers(), isEmpty);
    });

    test('a code works one time, and not after its time', () async {
      final a = await device('A');
      final b = await device('B');
      final c = await device('C');
      final (_, code) = await a.service.openWindow(
        askDigits: (_) async => true,
        hosts: ['127.0.0.1'],
      );
      await b.service.linkByCode(code, (_) async => true);
      await expectLater(
        c.service.linkByCode(code, (_) async => true),
        stops(SyncStop.linkClosed),
      );
      final (window, late) = await a.service.openWindow(
        askDigits: (_) async => true,
        hosts: ['127.0.0.1'],
        time: const Duration(milliseconds: 50),
      );
      await window.closed;
      await expectLater(
        c.service.linkByCode(late, (_) async => true),
        stops(SyncStop.linkClosed),
      );
      expect(await c.service.peers(), isEmpty);
    });

    test('a wrong secret fails, and the correct code still works', () async {
      final a = await device('A');
      final b = await device('B');
      final (window, code) = await a.service.openWindow(
        askDigits: (_) async => true,
        hosts: ['127.0.0.1'],
      );
      final wrong = LinkCode(
        key: code.key,
        secret: Uint8List(16),
        hosts: code.hosts,
        port: code.port,
      );
      for (var i = 0; i < linkAttempts + 1; i++) {
        await expectLater(
          b.service.linkByCode(wrong, (_) async => true),
          stops(SyncStop.linkWrong),
        );
      }
      expect(window.isOpen, isTrue);
      await b.service.linkByCode(code, (_) async => true);
      await synced(a, b);
    });

    test('five attempts with wrong digits close the window', () async {
      final a = await device('A');
      final b = await device('B');
      final (window, _) = await a.service.openWindow(
        askDigits: (_) async => false,
      );
      Future<void> attempt() => b.service.linkByDigits(
        ['127.0.0.1'],
        a.service.listeningPort!,
        (_) async => true,
      );
      for (var i = 0; i < linkAttempts; i++) {
        expect(window.isOpen, isTrue);
        await expectLater(attempt(), stops(SyncStop.linkDeclined));
      }
      expect(window.isOpen, isFalse);
      await expectLater(attempt(), stops(SyncStop.linkClosed));
    });

    test('a link works while other connections say nothing', () async {
      final a = await device('A');
      final b = await device('B');
      await a.service.start();
      final silent = <ByteLink>[];
      addTearDown(() {
        for (final each in silent) {
          each.close();
        }
      });
      for (var i = 0; i < 12; i++) {
        silent.add(await dialSocket('127.0.0.1', a.service.listeningPort!));
      }
      await b.link(a);
      await synced(a, b);
    });

    test('a device with a different key cannot use the code of A', () async {
      final a = await device('A');
      final b = await device('B');
      final bad = await device('Bad');
      final (_, code) = await a.service.openWindow(
        askDigits: (_) async => true,
      );
      final (_, trap) = await bad.service.openWindow(
        askDigits: (_) async => true,
      );
      await expectLater(
        b.service.linkByCode(
          LinkCode(
            key: code.key,
            secret: code.secret,
            hosts: ['127.0.0.1'],
            port: trap.port,
          ),
          (_) async => true,
        ),
        stops(SyncStop.notLinked),
      );
      expect(await bad.service.peers(), isEmpty);
    });

    test('a device in the middle makes different digits', () async {
      final a = await device('A', alone: true);
      final b = await device('B', alone: true);
      final keys = NoiseKeys.generate(sodium);
      final seen = <String>[];
      await a.service.openWindow(
        askDigits: (d) async {
          seen.add(d);
          return true;
        },
      );
      // It answers B, connects to A, and moves each message.
      final server = await ServerSocket.bind('127.0.0.1', 0);
      addTearDown(server.close);
      unawaited(() async {
        final socket = await server.first;
        final toB = await SyncChannel.answer(sodium, SocketLink(socket), keys);
        final toA = await SyncChannel.connect(
          sodium,
          await dialSocket('127.0.0.1', a.service.listeningPort!),
          keys,
          accept: (_) => true,
        );
        Future<void> move(SyncChannel from, SyncChannel to) async {
          for (;;) {
            final message = await from.receive();
            if (message == null) return;
            await to.send(message);
          }
        }

        unawaited(move(toA, toB).then((_) {}, onError: (_) {}));
        await move(toB, toA).then((_) {}, onError: (_) {});
      }());
      // The commit of A is for a different handshake, so B sees the attack.
      await expectLater(
        b.service.linkByDigits(['127.0.0.1'], server.port, (d) async {
          seen.add(d);
          return true;
        }),
        stops(SyncStop.linkWrong),
      );
      expect(seen.toSet(), hasLength(seen.length));
      expect(await b.service.peers(), isEmpty);
      expect(await a.service.peers(), isEmpty);
    });

    test('digits depend on the handshake and on the two values', () {
      final one = Uint8List(16);
      final two = Uint8List(16)..[0] = 1;
      final hash = Uint8List(32);
      final other = Uint8List(32)..[5] = 9;
      expect({
        linkDigits(one, two, hash),
        linkDigits(two, one, hash),
        linkDigits(one, two, other),
        linkDigits(one, one, hash),
      }, hasLength(4));
    });

    test('a code from a stranger cannot point to the internet', () {
      final good = LinkCode(
        key: Uint8List(32),
        secret: Uint8List(16),
        hosts: const ['192.168.1.4', 'fd00::1'],
        port: 47820,
      );
      expect('${LinkCode.parse('$good')}', '$good');
      for (final bad in [
        '$good'.replaceFirst('192.168.1.4', '8.8.8.8'),
        '$good'.replaceFirst('192.168.1.4', 'example.com'),
        '$good'.replaceFirst('47820', '0'),
        '$good'.replaceFirst('kabinett', 'https'),
        '$good'.replaceFirst('k=AAAA', 'k='),
        'hello',
        '',
      ]) {
        expect(LinkCode.parse(bad), isNull, reason: bad);
      }
    });
  });

  group('Security', () {
    test('a device that is not linked gets no data and no name', () async {
      final a = await device('Secret name');
      final collection = await addCollection(a.store);
      await addThing(a.store, collection, {'name': 'Secret thing'});
      await a.service.start();
      final channel = await SyncChannel.connect(
        sodium,
        await dialSocket('127.0.0.1', a.service.listeningPort!),
        NoiseKeys.generate(sodium),
        accept: (_) => true,
      );
      await channel.send(
        const SyncMessage(MessageKind.hello, {
          'mode': 'sync',
          'protocol': 1,
          'data': 1,
          'wall': 0,
          'last': 0,
          'device': cardTypeId,
          'name': 'x',
          'database': cardTypeId,
        }),
      );
      await channel.send(const SyncMessage(MessageKind.pull, {'after': 0}));
      final answer = (await channel.receive())!;
      expect(answer.kind, MessageKind.refuse);
      expect(answer.json, {'reason': 'notLinked'});
      Object? next;
      try {
        next = await channel.receive();
      } on SyncException {
        // The other side closed.
      }
      expect(next, isNull);
      channel.close();
    });

    test('the traffic and the discovery hold no readable data', () async {
      final spies = <SpyLink>[];
      final a = await device('Name of A');
      final b = await device(
        'Name of B',
        dial: (host, port) async {
          final spy = SpyLink(await dialSocket(host, port));
          spies.add(spy);
          return spy;
        },
      );
      final collection = await addCollection(a.store);
      await addThing(a.store, collection, {'name': 'Visible thing'});
      await b.link(a);
      await synced(a, b);
      final traffic = latin1.decode([
        for (final spy in spies) ...spy.seen.toBytes(),
      ]);
      expect(traffic.length, greaterThan(500));
      for (final word in ['Visible', 'Name of', 'Cards', 'records', 'hello']) {
        expect(traffic, isNot(contains(word)));
      }
      for (final each in [a, b]) {
        final shown = (each.service.finder as TestFinder).shown;
        expect(shown, matches(RegExp(r'^[a-z0-9]{8}$')));
      }
    });

    test('a changed byte ends the connection and changes no data', () async {
      final a = await device('A', alone: true);
      final b = await device('B', alone: true);
      await b.link(a);
      await synced(a, b);
      await b.service.stop();
      final collection = await addCollection(a.store);
      await addThing(a.store, collection, {'name': 'X'});
      final before = await b.store.fingerprint();
      final peer = (await b.service.peers()).single;
      final socket = await dialSocket('127.0.0.1', a.service.listeningPort!);
      var count = 0;
      final channel = await SyncChannel.connect(
        sodium,
        SpyLink(
          socket,
          change: (bytes) =>
              ++count < 3 ? bytes : (Uint8List.fromList(bytes)..last ^= 1),
        ),
        NoiseKeys.fromSecret(sodium, b.keys.secret!),
        accept: (key) => keyText(key) == peer.publicKey,
      );
      await channel.send(const SyncMessage(MessageKind.ping));
      await expectLater(
        channel.receive().then(
          (m) => m ?? (throw const SyncException(SyncStop.lost)),
        ),
        stops(SyncStop.lost),
      );
      expect(await b.store.fingerprint(), before);
    });

    test('a first message must be small, packed and unpacked', () async {
      final a = await device('A', alone: true);
      await a.service.start();
      final random = Random(1);
      Future<Object?> answer(Map<String, Object?> more) async {
        final channel = await SyncChannel.connect(
          sodium,
          await dialSocket('127.0.0.1', a.service.listeningPort!),
          NoiseKeys.generate(sodium),
          accept: (_) => true,
        );
        await channel.send(
          SyncMessage(MessageKind.hello, {'mode': 'sync', ...more}),
        );
        try {
          return (await channel.receive())?.json['reason'];
        } on SyncException {
          return null;
        } finally {
          channel.close();
        }
      }

      // A small message gets an answer. A large one gets none.
      expect(await answer({'name': 'x' * 10000}), 'notLinked');
      expect(await answer({'name': 'x' * maxFirstMessage}), isNull);
      expect(
        await answer({
          'name': [
            for (var i = 0; i < maxFirstMessage; i++) random.nextInt(1 << 30),
          ],
        }),
        isNull,
      );
      expect(await answer(const {}), 'notLinked');
    });

    test('noise, large sizes, and bombs do not harm a device', () async {
      final a = await device('A', alone: true);
      final b = await device('B', alone: true);
      await b.link(a);
      await synced(a, b);
      await b.service.stop();
      final port = a.service.listeningPort!;
      final random = Random(1);
      for (var i = 0; i < 20; i++) {
        final socket = await Socket.connect('127.0.0.1', port);
        socket.add([for (var j = 0; j < 400; j++) random.nextInt(256)]);
        await socket.flush();
        socket.destroy();
      }
      Future<SyncChannel> asB() async => SyncChannel.connect(
        sodium,
        SocketLink(await Socket.connect('127.0.0.1', port)),
        NoiseKeys.fromSecret(sodium, b.keys.secret!),
        accept: (_) => true,
      );
      final before = await a.store.fingerprint();
      for (final message in <SyncMessage>[
        const SyncMessage(MessageKind.pull, {'after': 0}),
        const SyncMessage(MessageKind.hello, {'mode': 'sync'}),
        SyncMessage(MessageKind.hello, {
          'mode': 'sync',
          'text': 'x' * (maxSyncMessage + 10),
        }),
      ]) {
        final channel = await asB();
        await channel.send(message).then((_) {}, onError: (_) {});
        await channel.receive().then((_) {}, onError: (_) {});
        channel.close();
      }
      expect(await a.store.fingerprint(), before);
      await b.service.start();
      await synced(a, b);
    });
  });

  test('changes pass through a device', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    final c = await device('C', alone: true);
    await b.link(a);
    await synced(a, b);
    await b.link(c);
    await synced(b, c);
    final collection = await addCollection(a.store);
    await addThing(a.store, collection, {'name': 'From A'});
    await until(() => haveSame([a, b, c]));
    expect(await c.service.peers(), hasLength(1));
    expect(
      (await c.store.db.select(c.store.db.things).get()).single.title,
      'From A',
    );
  });

  test('a removed device gets nothing, and a new link works', () async {
    final a = await device('A');
    final b = await device('B');
    final c = await device('C');
    await b.link(a);
    await c.link(a);
    await c.link(b);
    await synced(a, b);
    await synced(a, c);
    await synced(b, c);
    await c.service.stop();
    final oldKey = c.keys.secret;

    // Only A removes it. B hears it through the sync.
    await a.service.remove(c.store.deviceId);
    await until(() async => (await b.service.peers()).length == 1);
    final collection = await addCollection(a.store);
    await addThing(a.store, collection, {'name': 'After'});
    await synced(a, b);

    // C tries to take the mark back, and to erase it.
    final record = deviceRecordId(
      keyText(NoiseKeys.fromSecret(sodium, oldKey!).public),
    );
    wall.advance(const Duration(minutes: 1));
    await b.store.merge(
      [
        RecordPatch(record, RecordKind.device, {
          'removed': (value: false, stamp: c.store.clock.next()),
        }),
      ],
      [PurgeMark(record, c.store.clock.next())],
      origin: c.store.deviceId,
    );
    await c.service.start();
    await until(() async => (await c.service.peers()).isEmpty);
    expect(await c.store.db.select(c.store.db.things).get(), isEmpty);
    expect(c.keys.secret, isNot(oldKey));
    expect(await b.service.peers(), hasLength(1));

    expect(c.service.wasRemoved, isTrue);
    await c.link(a);
    expect(c.service.wasRemoved, isFalse);
    await synced(a, c);
    expect(await c.store.db.select(c.store.db.things).get(), hasLength(1));
  });

  test('a removal ends an open connection', () async {
    final a = await device('A');
    final b = await device('B');
    await b.link(a);
    await synced(a, b);
    await a.service.remove(b.store.deviceId);
    await until(() async => (await b.service.peers()).isEmpty);
    await until(() => b.service.wasRemoved);
    expect(a.service.wasRemoved, isFalse);
    final collection = await addCollection(a.store);
    expect(collection, isNotEmpty);
    expect(await b.store.db.select(b.store.db.collections).get(), isEmpty);
  });

  test('a removal ends also when the other device reads nothing', () async {
    final a = await device('A');
    final b = await device('B');
    final collection = await addCollection(a.store);
    final thing = await addThing(a.store, collection, {'name': 'X'});
    final hash = await a.photos.add(picture(7, side: 1400));
    await a.library.addPhoto(thing, RecordKind.thing, hash);
    await b.link(a);
    await b.service.stop();
    await until(() => a.statusOf(b).phase == PeerPhase.away);
    final channel = await SyncChannel.connect(
      sodium,
      await dialSocket('127.0.0.1', a.service.listeningPort!),
      NoiseKeys.fromSecret(sodium, b.keys.secret!),
      accept: (_) => true,
    );
    addTearDown(channel.close);
    await channel.send(syncHello(b.store, 'B'));
    await channel.expect(MessageKind.hello);
    // The answers need more room than the network has.
    for (var i = 0; i < 14; i++) {
      await channel.send(
        SyncMessage(MessageKind.want, {
          'hash': hash,
          'small': false,
          'from': 0,
        }),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await a.service
        .remove(b.store.deviceId)
        .timeout(const Duration(seconds: 6));
    expect(await a.service.peers(), isEmpty);
  });

  test('a link to a removed device keeps the other links', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    final c = await device('C', alone: true);
    await b.link(a);
    await synced(a, b);
    // C has no address of B, so it hears nothing by itself.
    await b.link(c);
    await synced(b, c);
    await c.service.stop();
    await until(() => b.statusOf(c).phase == PeerPhase.away);
    await b.service.remove(c.store.deviceId);
    final oldKey = c.keys.secret;
    final key = b.keys.secret;

    await expectLater(b.link(c), stops(SyncStop.removedHere));
    expect((await b.service.peers()).single.name, 'A');
    expect(b.keys.secret, key);

    // C heard it, so a new code works.
    await until(() => c.keys.secret != oldKey);
    expect(await c.service.peers(), isEmpty);
    expect(c.service.window, isNull);
    await b.link(c);
    await synced(b, c);
    await synced(a, b);
  });

  for (final isCode in [true, false]) {
    final how = isCode ? 'a code' : 'digits';
    test('two devices that removed each other link with $how', () async {
      final a = await device('A', alone: true);
      final b = await device('B', alone: true);
      await b.link(a);
      await synced(a, b);
      await b.service.stop();
      await until(() => a.statusOf(b).phase == PeerPhase.away);
      await a.service.remove(b.store.deviceId);
      await a.service.stop();
      await b.service.remove(a.store.deviceId);

      Future<void> link() async {
        if (isCode) {
          await a.link(b);
          return;
        }
        await b.service.openWindow(askDigits: (_) async => true);
        await a.service.linkByDigits(
          ['127.0.0.1'],
          b.service.listeningPort!,
          (_) async => true,
        );
      }

      // Each device hears that it is removed, and makes a new key.
      final oldKey = b.keys.secret;
      await expectLater(link(), stops(SyncStop.removedHere));
      await until(() => b.keys.secret != oldKey);
      await expectLater(link(), stops(SyncStop.removed));
      await link();
      await synced(a, b);
    });
  }

  test('a removed device that links with digits hears it', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    final c = await device('C', alone: true);
    await b.link(a);
    // C has no address of B, so it hears nothing by itself.
    await b.link(c);
    await c.service.stop();
    await until(() => b.statusOf(c).phase == PeerPhase.away);
    await b.service.remove(c.store.deviceId);
    Future<DeviceIdentity> digits() async {
      await c.service.openWindow(askDigits: (_) async => true);
      return b.service.linkByDigits(
        ['127.0.0.1'],
        c.service.listeningPort!,
        (_) async => true,
      );
    }

    final oldKey = c.keys.secret;
    await expectLater(digits(), stops(SyncStop.removedHere));
    await until(() => c.keys.secret != oldKey);
    await digits();
    await synced(b, c);
    expect(await b.service.peers(), hasLength(2));
  });

  test('a removed device causes one new key only', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    await b.link(a);
    final old = NoiseKeys.fromSecret(sodium, b.keys.secret!);
    await b.service.stop();
    await until(() => a.statusOf(b).phase == PeerPhase.away);
    await a.service.remove(b.store.deviceId);
    Future<void> say() async {
      final channel = await SyncChannel.connect(
        sodium,
        await dialSocket('127.0.0.1', a.service.listeningPort!),
        old,
        accept: (_) => true,
      );
      await channel.refuse(SyncStop.removed);
    }

    final first = a.keys.secret;
    await say();
    await until(() => a.keys.secret != first);
    final second = a.keys.secret;
    final (window, _) = await a.service.openWindow(
      askDigits: (_) async => false,
    );
    await say();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(a.keys.secret, second);
    expect(window.isOpen, isTrue);
  });

  test('a device that says "removed" ends only its own link', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    final c = await device('C', alone: true);
    await b.link(a);
    await c.link(b);
    await synced(a, b);
    await c.service.stop();
    await until(() => b.statusOf(c).phase == PeerPhase.away);
    final key = b.keys.secret;
    final channel = await SyncChannel.connect(
      sodium,
      await dialSocket('127.0.0.1', b.service.listeningPort!),
      NoiseKeys.fromSecret(sodium, c.keys.secret!),
      accept: (_) => true,
    );
    await channel.send(syncHello(c.store, 'C'));
    await channel.expect(MessageKind.hello);
    await channel.refuse(SyncStop.removed);
    await until(() async => (await b.service.peers()).length == 1);
    expect((await b.service.peers()).single.name, 'A');
    expect(b.keys.secret, key);
    await synced(a, b);
  });

  test('clocks that differ stop the sync, and a repair starts it', () async {
    final late = TestWall(wall.now.add(const Duration(hours: 2)));
    final a = await device('A');
    final b = await device('B', clock: late);
    await b.link(a);
    await until(() => b.statusOf(a).stop == SyncStop.clock);
    await until(() => a.statusOf(b).stop == SyncStop.clock);
    late.now = wall.now;
    await synced(a, b);
  });

  test('a different version stops the sync with the correct advice', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    await b.link(a);
    await synced(a, b);
    await b.service.stop();
    for (final (version, advice, own) in [
      (syncProtocol + 1, 'updateThis', SyncStop.updateThis),
      (syncProtocol - 1, 'updateOther', SyncStop.updateOther),
    ]) {
      final channel = await SyncChannel.connect(
        sodium,
        await dialSocket('127.0.0.1', a.service.listeningPort!),
        NoiseKeys.fromSecret(sodium, b.keys.secret!),
        accept: (_) => true,
      );
      await channel.send(
        SyncMessage(MessageKind.hello, {
          'mode': 'sync',
          'protocol': version,
          'data': syncDataVersion,
        }),
      );
      expect((await channel.receive())!.json, {'reason': advice});
      await until(() => a.statusOf(b).stop == own);
      channel.close();
    }
  });

  group('Photos', () {
    Future<String> addPhoto(TestDevice to, String owner, int seed) async {
      final hash = await to.photos.add(picture(seed));
      await to.library.addPhoto(owner, RecordKind.thing, hash);
      return hash;
    }

    test('go after the records, small and full', () async {
      final a = await device('A');
      final b = await device('B');
      final collection = await addCollection(a.store);
      final thing = await addThing(a.store, collection, {'name': 'X'});
      final hashes = [for (var i = 0; i < 3; i++) await addPhoto(a, thing, i)];
      await b.link(a);
      await synced(a, b);
      for (final hash in hashes) {
        expect(b.photos.thumbnail(hash).existsSync(), isTrue);
        expect(
          await b.photos.file(hash).readAsBytes(),
          await a.photos.file(hash).readAsBytes(),
        );
      }
    });

    test('continue after a cut, and pass through a device', () async {
      final sent = <int>[];
      var cut = true;
      final a = await device('A', alone: true);
      final b = await device(
        'B',
        alone: true,
        dial: (host, port) async {
          final spy = SpyLink(
            await dialSocket(host, port),
            cutAfter: cut ? 400 * 1000 : null,
          );
          unawaited(
            Future<void>.delayed(const Duration(seconds: 1))
                .then((_) => sent.add(spy.seen.length)),
          );
          return spy;
        },
      );
      final collection = await addCollection(a.store);
      final thing = await addThing(a.store, collection, {'name': 'X'});
      final hash = await a.photos.add(picture(7, side: 1400));
      final size = await a.photos.file(hash).length();
      expect(size, greaterThan(700 * 1000), reason: 'It must need two tries');
      await a.library.addPhoto(thing, RecordKind.thing, hash);
      await b.link(a);
      await until(
        () =>
            b.photos.has(hash) ||
            (b.photos.incoming(hash).existsSync() &&
                b.photos.incoming(hash).lengthSync() > 0),
      );
      expect(b.photos.has(hash), isFalse);
      cut = false;
      await synced(a, b);
      expect(b.photos.has(hash), isTrue);

      final c = await device('C', alone: true);
      await c.link(b);
      await synced(b, c);
      expect(c.photos.has(hash), isTrue);
    });

    test('a photo with a wrong content is not saved', () async {
      final a = await device('A');
      final b = await device('B');
      final collection = await addCollection(a.store);
      final thing = await addThing(a.store, collection, {'name': 'X'});
      final hash = await addPhoto(a, thing, 1);
      final file = a.photos.file(hash);
      final bytes = await file.readAsBytes();
      bytes[bytes.length ~/ 2] ^= 1;
      await file.writeAsBytes(bytes);
      await b.link(a);
      await until(() => b.statusOf(a).phase == PeerPhase.synced);
      expect(b.photos.has(hash), isFalse);
      expect(b.photos.incoming(hash).existsSync(), isFalse);
    });
  });

  test('a device with a new database sends all of its data again', () async {
    final a = await device('A');
    final b = await device('B');
    await b.link(a);
    await synced(a, b);
    final db = b.store.db;
    // The state of B after A got a new database: the count is from the old one.
    await b.service.stop();
    await db.customStatement(
      "UPDATE peers SET received = 999999, database = 'old'",
    );
    final collection = await addCollection(a.store);
    await addThing(a.store, collection, {'name': 'X'});
    await b.service.start();
    await synced(a, b);
  });

  test('the size of a message counts bytes, and never too few', () {
    for (final json in <Object?>[
      'Latin',
      '\u6f22\u5b57',
      '\u00fc\u{1f600}\ud83d',
      '"\\\n\u0001',
      [1, -2.5, null, true, 'x', <Object?>[], 1e300],
      {
        'a"': {'b': <Object?>[]},
        '\u6f22': -123456789012,
      },
    ]) {
      final real = utf8.encode(jsonEncode(json)).length;
      expect(jsonBytes(json), greaterThanOrEqualTo(real), reason: '$json');
      expect(jsonBytes(json), lessThanOrEqualTo(3 * real + 4), reason: '$json');
    }
  });

  test('long texts in Japanese go across, also to version 1.0.0', () async {
    final a = await device('A');
    final b = await device('B');
    final first = await FirstVersion.start(sodium, net, wall);
    addTearDown(first.close);
    final collection = await addCollection(a.store);
    await a.store.write([
      for (var i = 0; i < 700; i++)
        Edit(RecordKind.thing, newId(), {
          'owner': collection,
          'v:name': 'T$i',
          'v:about': '\u6f22' * 8600,
        }),
    ]);
    await b.link(a);
    await synced(a, b);
    await first.link(a);
    await first.connect(a);
    await until(
      () async =>
          await a.store.fingerprint() == await first.store.fingerprint(),
    );
  });

  group('The switch', () {
    test('ends on after a fast stop and start', () async {
      final a = await TestDevice.start(
        sodium,
        'A',
        pause: const Duration(milliseconds: 30),
      );
      open.add(a);
      final finder = a.service.finder as TestFinder;
      await a.service.start();
      final stops = a.service.stop();
      await a.service.start();
      await stops;
      expect(a.service.isRunning, isTrue);
      expect(a.service.listeningPort, isNotNull);
      expect(finder.isOn, isTrue);

      final starts = a.service.start();
      await a.service.stop();
      await starts;
      expect(a.service.isRunning, isFalse);
      expect(a.service.listeningPort, isNull);
      expect(finder.isOn, isFalse);
    });

    test('works after a start that failed', () async {
      final a = await TestDevice.start(sodium, 'A', keys: LockedKeys());
      open.add(a);
      await expectLater(a.service.start(), throwsA(isA<FileSystemException>()));
      expect(a.service.isRunning, isFalse);
      await a.service.start();
      expect(a.service.isRunning, isTrue);
      expect(a.service.listeningPort, isNotNull);
    });

    test('opens a window while it starts', () async {
      final a = await device('A');
      final starts = a.service.start();
      final (_, code) = await a.service.openWindow(
        askDigits: (_) async => true,
        hosts: ['127.0.0.1'],
      );
      await starts;
      expect(code.port, a.service.listeningPort);
    });
  });

  test('a stop ends after the new name of a device was not saved', () async {
    final a = await device('A', alone: true);
    final b = await device('B', alone: true);
    await b.link(a);
    await synced(a, b);
    await b.service.stop();
    final db = b.store.db;
    await db.customStatement("UPDATE peers SET name = 'Old name'");
    await db.customStatement(
      'CREATE TRIGGER no_room BEFORE UPDATE OF name ON peers '
      "BEGIN SELECT RAISE(ABORT, 'The disk is full'); END",
    );
    final states = <PeerPhase>[];
    final heard = b.service.changes.listen(
      (_) => states.add(b.statusOf(a).phase),
    );
    addTearDown(heard.cancel);
    await b.service.start();
    await until(() => states.contains(PeerPhase.syncing));
    await db.customSelect('SELECT 1').get();
    await b.service.stop().timeout(const Duration(seconds: 5));
    await db.customStatement('DROP TRIGGER no_room');
    await b.service.start();
    await synced(a, b);
    expect((await b.service.peers()).single.name, 'A');
  });

  test('a close waits for a search that still uses the database', () async {
    Completer<void>? dialed;
    final a = await device('A', alone: true);
    final b = await device(
      'B',
      alone: true,
      dial: (host, port) async {
        final link = await dialSocket(host, port);
        if (dialed case final signal? when !signal.isCompleted) {
          signal.complete();
          // The close comes now, and the search goes on after it.
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        return link;
      },
    );
    await b.link(a);
    await synced(a, b);
    await b.service.stop();
    dialed = Completer();
    await b.service.start();
    await dialed.future;
    await b.close();
    open.remove(b);
    // A search that comes too late fails here, and the test sees it.
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });

  group('An old copy of a database', () {
    late Directory folder;
    late File file;
    late MemoryKeys keys;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('kabinett_old');
      file = File('${folder.path}/a.db');
      keys = MemoryKeys();
    });
    tearDown(() async {
      // Windows does not delete a database that is open.
      await closeAll();
      await folder.delete(recursive: true);
    });

    Future<TestDevice> openA() async => TestDevice.start(
      sodium,
      'A',
      net: net,
      wall: wall,
      keys: keys,
      store: await Store.open(
        KabinettDatabase(NativeDatabase(file)),
        wall: wall.call,
      ),
    );

    /// Syncs A with B, and puts the database of A back to the time before the
    /// item "Later".
    Future<String> goBack(TestDevice b) async {
      var a = await openA();
      final collection = await addCollection(a.store);
      await addThing(a.store, collection, {'name': 'Old'});
      await b.link(a);
      await addThing(b.store, collection, {'name': 'Old on B'});
      await synced(a, b);
      await a.close();
      final copy = await file.copy('${folder.path}/copy.db');

      a = await openA();
      await a.service.start();
      wall.advance();
      await addThing(a.store, collection, {'name': 'Later'});
      await addThing(b.store, collection, {'name': 'Later on B'});
      await synced(a, b);
      await a.close();
      await copy.copy(file.path);
      wall.advance();
      return collection;
    }

    Future<List<String>> titles(TestDevice of) async => [
      for (final row in await of.store.db.select(of.store.db.things).get())
        row.title,
    ]..sort();

    test('gets its rows back', () async {
      final b = await device('B');
      await goBack(b);
      final a = await openA();
      open.add(a);
      await a.service.start();
      await synced(a, b);
      expect(await titles(a), ['Later', 'Later on B', 'Old', 'Old on B']);
      expect(await titles(b), await titles(a));
    });

    test('gives its new rows too', () async {
      final b = await device('B');
      final collection = await goBack(b);
      final a = await openA();
      open.add(a);
      for (var i = 0; i < 9; i++) {
        await addThing(a.store, collection, {'name': 'New $i'});
      }
      await a.service.start();
      await synced(a, b);
      expect(await titles(a), hasLength(13));
      expect(await titles(b), await titles(a));
    });

    test('gets its rows back after a cut', () async {
      final b = await device('B');
      await goBack(b);
      var a = await openA();
      // The first connection ends before an answer can come.
      final peer = (await a.service.peers()).single;
      final channel = await SyncChannel.connect(
        sodium,
        await dialSocket('127.0.0.1', b.service.listeningPort!),
        NoiseKeys.fromSecret(sodium, keys.secret!),
        accept: (_) => true,
      );
      await channel.send(syncHello(a.store, 'A', peer));
      final hello = await channel.expect(MessageKind.hello);
      final session = SyncSession(
        store: a.store,
        photos: a.photos,
        channel: channel,
        peer: peer.device,
        hello: hello,
        claims: {},
        times: quick,
      );
      final ends = expectLater(session.run(), stops(SyncStop.lost));
      session.stop();
      await ends;
      expect(await PeerNotes(a.store.db, peer.device).needsWhole(), isTrue);
      await a.close();

      a = await openA();
      open.add(a);
      await a.service.start();
      await synced(a, b);
      expect(await titles(a), ['Later', 'Later on B', 'Old', 'Old on B']);
    });

    test('gets its rows back after a new link', () async {
      final b = await device('B');
      await goBack(b);
      // The storage of the keys did not come back with the database.
      keys.secret = null;
      final a = await openA();
      open.add(a);
      await a.link(b);
      await synced(a, b);
      expect(await titles(a), ['Later', 'Later on B', 'Old', 'Old on B']);
    });

    test('is not found when nothing went back', () async {
      final b = await device('B');
      var a = await openA();
      final collection = await addCollection(a.store);
      await b.link(a);
      await synced(a, b);
      for (var i = 0; i < 3; i++) {
        await a.close();
        await addThing(b.store, collection, {'name': 'B $i'});
        a = await openA();
        final known = await PeerNotes(a.store.db, b.store.deviceId).given();
        expect(
          (await b.service.peers()).single.received,
          lessThanOrEqualTo(known!),
        );
        await addThing(a.store, collection, {'name': 'A $i'});
        await a.service.start();
        await synced(a, b);
        final given = await PeerNotes(a.store.db, b.store.deviceId).given();
        expect(given, a.store.lastSeq);
        expect((await b.service.peers()).single.received, given);
      }
      open.add(a);
    });
  });

  group('Version 1.0.0', () {
    for (final newDials in [false, true]) {
      final who = newDials ? 'new' : 'old';
      test('syncs in the two directions when the $who one connects', () async {
        final a = await device('New');
        final first = await FirstVersion.start(sodium, net, wall);
        addTearDown(first.close);
        final collection = await addCollection(a.store);
        await addThing(a.store, collection, {'name': 'From new'});
        await first.link(a);
        newDials ? await first.listen() : await first.connect(a);
        Future<bool> same() async =>
            await a.store.fingerprint() == await first.store.fingerprint();
        await until(same);
        await first.add(collection, 'From old');
        await until(same);
        await addThing(a.store, collection, {'name': 'More from new'});
        await until(same);
        expect(
          await first.store.db.select(first.store.db.things).get(),
          hasLength(3),
        );
        await until(
          () =>
              a.service.statusOf(first.store.deviceId).phase ==
              PeerPhase.synced,
        );

        // A second connection continues at the same row.
        first.disconnect();
        await until(
          () =>
              a.service.statusOf(first.store.deviceId).phase !=
              PeerPhase.synced,
        );
        await addThing(a.store, collection, {'name': 'While away'});
        if (!newDials) await first.connect(a);
        await until(same);
        expect(first.seen.map((m) => m.json['again']), everyElement(isNull));
      });
    }
  });

  test(
    'four devices with random edits and cuts end with the same data',
    () async {
      final seed = int.tryParse(Platform.environment['SEED'] ?? '') ?? 20261229;
      final random = Random(seed);
      printOnFailure('SEED=$seed');
      Future<ByteLink> dial(String host, int port) async => SpyLink(
        await dialSocket(host, port),
        cutAfter: random.nextInt(3) == 0 ? 2000 + random.nextInt(60000) : null,
      );
      final all = [for (var i = 0; i < 4; i++) await device('D$i', dial: dial)];
      final collection = await addCollection(all.first.store);
      // A chain, and one short way.
      for (final (a, b) in [(1, 0), (2, 1), (3, 2), (3, 0)]) {
        for (var tries = 0; ; tries++) {
          try {
            await all[a].link(all[b]);
            break;
          } on SyncException {
            if (tries > 20) rethrow;
          }
        }
      }
      await until(() => haveSame(all));
      final things = <String>[];
      for (var round = 0; round < 60; round++) {
        wall.advance(Duration(milliseconds: random.nextInt(4000)));
        final who = all[random.nextInt(4)];
        final id = things.isEmpty
            ? null
            : things[random.nextInt(things.length)];
        switch (random.nextInt(8)) {
          case 0 || 1 || 2:
            things.add(
              await addThing(who.store, collection, {'name': 'T$round'}),
            );
          case 3 || 4 when id != null:
            await who.store.write([
              Edit(RecordKind.thing, id, {'v:name': 'E$round'}),
            ]);
          case 5 when id != null:
            await who.store.write([Edit.delete(RecordKind.thing, id)]);
          case 6 when id != null:
            await who.store.purge([id]);
          case 7:
            who.service.isRunning
                ? await who.service.stop()
                : await who.service.start();
        }
        if (random.nextBool()) {
          await Future<void>.delayed(
            Duration(milliseconds: random.nextInt(30)),
          );
        }
      }
      for (final each in all) {
        await each.service.start();
      }
      await until(() => haveSame(all), limit: const Duration(seconds: 40));
      expect(
        await all.first.store.db.select(all.first.store.db.things).get(),
        isNotEmpty,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
