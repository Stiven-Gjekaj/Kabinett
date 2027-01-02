import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

/// The lines that not all of [texts] hold.
List<String> differences(List<String> texts) {
  final sets = [for (final text in texts) text.split('\n').toSet()];
  final all = sets.reduce((a, b) => a.union(b));
  return [
    for (final line in all)
      if (!sets.every((s) => s.contains(line)))
        '${[for (final s in sets) s.contains(line) ? 1 : 0]} $line',
  ];
}

void main() {
  late TestWall wall;
  late Store a;
  late Store b;

  setUp(() async {
    wall = TestWall();
    a = await openStore(wall);
    b = await openStore(wall);
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  Future<List<String>> notices(Store store) async => [
    for (final row in await store.db.select(store.db.notices).get()) row.kind,
  ];

  Future<void> both() async {
    await pass(a, b);
    await pass(b, a);
    expect(await a.fingerprint(), await b.fingerprint());
  }

  test('a write fills the tables for the screens', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'Éevee', 'power': 21});
    final row = (await thingRow(a, id))!;
    expect(row.title, 'Éevee');
    expect(row.sortTitle, 'eevee');
    expect(jsonDecode(row.fieldValues), containsPair('double', 42));
    final found = await a.db
        .customSelect(
          'SELECT id FROM thing_search WHERE thing_search MATCH ?',
          variables: [const Variable('eev*')],
        )
        .get();
    expect(found.single.read<String>('id'), id);
  });

  test('the history keeps the old value of each edit', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'One'});
    wall.advance();
    await a.write([
      Edit(RecordKind.thing, id, {'v:name': 'Two'}),
    ]);
    final rows = await (a.db.select(
      a.db.changes,
    )..where((c) => c.recordId.equals(id))).get();
    expect(rows.map((r) => r.field), ['*', 'v:name']);
    expect(rows.last.oldValue, '"One"');
    expect(rows.last.newValue, '"Two"');
  });

  test('a failure in a write leaves the data as it was', () async {
    final collection = await addCollection(a);
    final before = await a.fingerprint();
    final seq = a.lastSeq;
    await expectLater(
      a.write([
        Edit(RecordKind.thing, newId(), {'owner': collection}),
        Edit(RecordKind.tag, collection, {'name': 'wrong kind'}),
      ]),
      throwsA(isA<InvalidFileException>()),
    );
    expect(await a.fingerprint(), before);
    expect(a.lastSeq, seq);
  });

  test('a failure halfway through a merge leaves the data as it was', () async {
    final collection = await addCollection(a);
    await addThing(a, collection, {'name': 'One'});
    final before = await b.fingerprint();
    final batch = await a.readSince(0);
    await expectLater(
      b.merge(
        batch.patches,
        batch.purges,
        inTransaction: () => throw const SocketException('gone'),
      ),
      throwsA(isA<SocketException>()),
    );
    expect(await b.fingerprint(), before);
    expect(await b.db.select(b.db.things).get(), isEmpty);
  });

  test('edits of different fields on two devices stay', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'One'});
    await pass(a, b);
    await a.write([
      Edit(RecordKind.thing, id, {'v:number': '4'}),
    ]);
    await b.write([
      Edit(RecordKind.thing, id, {'v:language': 'de'}),
    ]);
    await both();
    final values = jsonDecode((await thingRow(a, id))!.fieldValues) as Map;
    expect(values['number'], '4');
    expect(values['language'], 'de');
  });

  test(
    'the later edit of one field wins, and the history keeps the other',
    () async {
      final collection = await addCollection(a);
      final id = await addThing(a, collection, {'name': 'One'});
      await pass(a, b);
      wall.advance();
      await a.write([
        Edit(RecordKind.thing, id, {'v:name': 'From A'}),
      ]);
      wall.advance();
      await b.write([
        Edit(RecordKind.thing, id, {'v:name': 'From B'}),
      ]);
      await both();
      for (final store in [a, b]) {
        expect((await thingRow(store, id))!.title, 'From B');
      }
      final lost = await (b.db.select(
        b.db.changes,
      )..where((c) => c.lost)).get();
      expect(lost.single.newValue, '"From A"');
    },
  );

  test('the same records two times have no effect', () async {
    final collection = await addCollection(a);
    await addThing(a, collection, {'name': 'One'});
    expect((await pass(a, b)).added, 3);
    final seq = b.lastSeq;
    expect((await pass(a, b)).isEmpty, isTrue);
    expect(b.lastSeq, seq);
  });

  test('A into B gives the same data as B into A', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'One'});
    await pass(a, b);
    await a.write([
      Edit(RecordKind.thing, id, {'v:name': 'A'}),
    ]);
    await b.write([
      Edit(RecordKind.thing, id, {'v:name': 'B'}),
      Edit(RecordKind.tag, newId(), {'name': 'new'}),
    ]);
    final c = await openStore(wall);
    final d = await openStore(wall);
    await pass(a, c);
    await pass(b, c);
    await pass(b, d);
    await pass(a, d);
    expect(await c.fingerprint(), await d.fingerprint());
    await c.close();
    await d.close();
  });

  group('a large merge', () {
    test('gives the same result as many small ones', () async {
      final shelf = await addCollection(a);
      await a.write([
        for (var i = 0; i < 1300; i++) ...[
          Edit(RecordKind.thing, 'thing-$i', {
            'owner': shelf,
            'v:name': 'Item $i',
          }),
          Edit(RecordKind.copy, 'copy-$i', {'owner': 'thing-$i'}),
        ],
      ]);
      await a.write([Edit.delete(RecordKind.thing, 'thing-700')]);
      await a.purge(['thing-900']);
      final all = await a.readSince(0, limit: 1 << 30);
      // The worst order: each copy comes before its item.
      final turned = all.patches.reversed.toList();
      final result = await b.merge(turned, all.purges);
      expect(result.added, all.patches.length);

      final small = await openStore(wall);
      addTearDown(small.close);
      await small.merge(const [], all.purges);
      for (var i = 0; i < turned.length; i += 200) {
        await small.merge(turned.skip(i).take(200), const []);
      }
      Future<List<Object?>> rows(Store store) async => [
        for (final table in ['collections', 'things', 'copies'])
          for (final row
              in await store.db
                  .customSelect('SELECT * FROM $table ORDER BY id')
                  .get())
            '${row.data}',
      ];
      expect(await rows(b), await rows(a));
      expect(await rows(small), await rows(a));
    });

    test('reports its progress, and a stop changes nothing', () async {
      final shelf = await addCollection(a);
      await a.write([
        for (var i = 0; i < 1300; i++)
          Edit(RecordKind.thing, 'thing-$i', {'owner': shelf}),
      ]);
      final all = await a.readSince(0, limit: 1 << 30);
      final before = await b.fingerprint();
      final cancel = Cancel();
      final parts = <double>[];
      await expectLater(
        b.merge(
          all.patches,
          all.purges,
          onProgress: (part) {
            parts.add(part);
            if (parts.length == 2) cancel.stop();
          },
          cancel: cancel,
        ),
        throwsA(isA<CancelledException>()),
      );
      expect(parts, hasLength(2));
      expect(await b.fingerprint(), before);
      expect(b.lastSeq, 0);
      parts.clear();
      await b.merge(all.patches, all.purges, onProgress: parts.add);
      expect(parts.last, 1);
      expect(parts, hasLength(greaterThan(2)));
    });

    test('changes nothing when a part of it fails', () async {
      final shelf = await addCollection(a);
      await b.write([
        Edit(RecordKind.location, 'thing-1200', {'name': 'Box'}),
      ]);
      await a.write([
        for (var i = 0; i < 1300; i++)
          Edit(RecordKind.thing, 'thing-$i', {'owner': shelf}),
      ]);
      final all = await a.readSince(0, limit: 1 << 30);
      await expectLater(
        b.merge(all.patches, all.purges),
        throwsA(isA<InvalidFileException>()),
      );
      expect(await b.db.select(b.db.things).get(), isEmpty);
      expect(await b.db.select(b.db.collections).get(), isEmpty);
    });
  });

  test('a preview does not take back the clock of a write before it', () async {
    final shelf = await addCollection(a);
    final batch = await a.readSince(0, limit: 1 << 30);
    final first = b.write([
      Edit(RecordKind.location, 'box', {'name': 'Box'}),
    ]);
    final preview = b.previewMerge(batch.patches, batch.purges);
    await Future.wait([first, preview]);
    final seq = b.lastSeq;
    await b.write([
      Edit(RecordKind.location, 'case', {'name': 'Case'}),
    ]);
    expect(b.lastSeq, greaterThan(seq));
    final rows = await b.db.select(b.db.registers).get();
    expect({for (final row in rows) row.seq}, hasLength(rows.length));
    expect(shelf, isNotEmpty);
  });

  group('delete against edit', () {
    late String id;
    setUp(() async {
      final collection = await addCollection(a);
      id = await addThing(a, collection, {'name': 'One'});
      await pass(a, b);
      wall.advance();
    });

    test('a later edit keeps the item and tells the user', () async {
      await a.write([Edit.delete(RecordKind.thing, id)]);
      wall.advance();
      await b.write([
        Edit(RecordKind.thing, id, {'v:name': 'Kept'}),
      ]);
      await both();
      for (final store in [a, b]) {
        expect((await thingRow(store, id))!.alive, isTrue);
        expect(await notices(store), ['keptEdited']);
      }
    });

    test('a later edit of a copy keeps the item too', () async {
      await a.write([Edit.delete(RecordKind.thing, id)]);
      wall.advance();
      await addCopy(b, id);
      await both();
      expect((await thingRow(a, id))!.alive, isTrue);
    });

    test('a later delete wins', () async {
      await b.write([
        Edit(RecordKind.thing, id, {'v:name': 'Old edit'}),
      ]);
      wall.advance();
      await a.write([Edit.delete(RecordKind.thing, id)]);
      await both();
      expect((await thingRow(b, id))!.alive, isFalse);
      expect(await notices(b), isEmpty);
    });

    test('a restore brings the item back', () async {
      await a.write([Edit.delete(RecordKind.thing, id)]);
      await a.write([Edit.restore(RecordKind.thing, id)]);
      expect((await thingRow(a, id))!.alive, isTrue);
    });
  });

  group('purge', () {
    test('wins against a later edit and a new copy', () async {
      final collection = await addCollection(a);
      final id = await addThing(a, collection, {'name': 'One'});
      await pass(a, b);
      wall.advance();
      await a.purge([id]);
      wall.advance();
      await b.write([
        Edit(RecordKind.thing, id, {'v:name': 'Late'}),
      ]);
      await addCopy(b, id);
      await both();
      for (final store in [a, b]) {
        expect(await thingRow(store, id), isNull);
        expect(await store.db.select(store.db.copies).get(), isEmpty);
      }
      // The device with the lost edit tells its user.
      expect(await notices(b), contains('erasedElsewhere'));
    });

    test('a copy that arrives before the marker goes too', () async {
      final collection = await addCollection(a);
      final id = await addThing(a, collection, {'name': 'One'});
      await pass(a, b);
      await addCopy(b, id);
      await pass(b, a);
      await b.purge([id]);
      await both();
      expect(await a.db.select(a.db.copies).get(), isEmpty);
    });

    test('gives only the photos that nothing else uses', () async {
      final collection = await addCollection(a);
      final one = await addThing(a, collection, {'name': 'One'});
      final two = await addThing(a, collection, {'name': 'Two'});
      final shared = 'a' * 64;
      final alone = 'b' * 64;
      await a.write([
        for (final (owner, hash) in [
          (one, shared),
          (two, shared),
          (one, alone),
        ])
          Edit(RecordKind.photo, newId(), {'owner': owner, 'hash': hash}),
      ]);
      expect(await a.purge([one]), {alone});
    });

    test('the history of an item forgets each erased tag', () async {
      final item = await addThing(a, await addCollection(a), {'name': 'One'});
      final tags = [newId(), newId(), newId()];
      await a.write([
        for (final tag in tags) Edit(RecordKind.tag, tag, {'name': tag}),
        Edit(RecordKind.thing, item, {
          for (final tag in tags) 'tag:$tag': true,
        }),
      ]);
      await a.purge(tags.take(2));
      expect(
        [
          for (final row in await a.db.select(a.db.changes).get())
            if (row.field.startsWith('tag:')) row.field,
        ],
        ['tag:${tags.last}'],
      );
    });

    test('no erased text stays in the files of the database', () async {
      final folder = await Directory.systemTemp.createTemp('kabinett');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/data.db');
      final store = await Store.open(
        KabinettDatabase(
          NativeDatabase(
            file,
            setup: (db) => db.execute('PRAGMA journal_mode = WAL'),
          ),
        ),
        wall: wall.call,
      );
      final collection = await addCollection(store);
      const secret = 'zanzibarquetzal';
      final ids = <String>[];
      for (var i = 0; i < 200; i++) {
        ids.add(await addThing(store, collection, {'name': 'plain $i'}));
      }
      final id = await addThing(store, collection, {'name': secret});
      await store.write([
        Edit(RecordKind.thing, id, {'v:name': '$secret two'}),
        Edit(RecordKind.copy, newId(), {'owner': id, 'notes': secret}),
      ]);

      bool found() => folder.listSync().whereType<File>().any(
        (f) => latin1.decode(f.readAsBytesSync()).contains(secret),
      );
      expect(found(), isTrue, reason: 'the test must see the text first');
      await store.write([Edit.delete(RecordKind.thing, id)]);
      await store.purge([id]);
      expect(found(), isFalse);
      await store.close();
      expect(found(), isFalse);
    });
  });

  group('locations', () {
    Future<Map<String, String?>> tree(Store store) async => {
      for (final row in await store.db.select(store.db.locations).get())
        row.name: row.parentId,
    };

    test('two moves that make a loop break at the last one', () async {
      final shelf = newId();
      final box = newId();
      final room = newId();
      await a.write([
        Edit(RecordKind.location, room, {'name': 'Room', 'parent': null}),
        Edit(RecordKind.location, shelf, {'name': 'Shelf', 'parent': room}),
        Edit(RecordKind.location, box, {'name': 'Box', 'parent': room}),
      ]);
      await pass(a, b);
      wall.advance();
      await a.write([
        Edit(RecordKind.location, shelf, {'parent': box}),
      ]);
      wall.advance();
      await b.write([
        Edit(RecordKind.location, box, {'parent': shelf}),
      ]);
      await both();
      for (final store in [a, b]) {
        expect(await tree(store), {'Room': null, 'Shelf': box, 'Box': null});
        expect(await notices(store), ['locationLoop']);
      }
    });
  });

  test('a type that two devices change keeps the two new fields', () async {
    await addCollection(a);
    await pass(a, b);
    FieldDef field(String key) =>
        FieldDef(key: key, label: key, kind: FieldKind.text);
    final type = cardType();
    await a.write([
      Store.typeEdit(
        type.copyWith(thingFields: [...type.thingFields, field('from_a')]),
      ),
    ]);
    await b.write([
      Store.typeEdit(
        type.copyWith(thingFields: [...type.thingFields, field('from_b')]),
      ),
    ]);
    await both();
    for (final store in [a, b]) {
      final row = (await store.db.select(store.db.types).get()).single;
      final keys = readStoredType(row.definition).thingFields.map((f) => f.key);
      expect(keys, containsAll(['from_a', 'from_b', 'name']));
    }
  });

  test('things that arrive before their type get their title later', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'One', 'number': '4'});
    final all = await a.readSince(0);
    final things = all.patches.where((p) => p.kind == RecordKind.thing);
    final rest = all.patches.where((p) => p.kind != RecordKind.thing);
    await b.merge(things, const []);
    expect((await thingRow(b, id))!.title, '');
    await b.merge(rest, const []);
    expect((await thingRow(b, id))!.title, 'One');
  });

  group('clock', () {
    test('a device with a wrong clock cannot win', () async {
      final far = TestWall(DateTime.utc(2031));
      final c = await openStore(far);
      await addCollection(c);
      final before = await a.fingerprint();
      await expectLater(pass(c, a), throwsA(isA<ClockDriftException>()));
      expect(await a.fingerprint(), before);
      await c.close();
    });

    test('a repair makes the data fit for a sync again', () async {
      final clock = TestWall(DateTime.utc(2031));
      final c = await openStore(clock);
      final collection = await addCollection(c);
      final id = await addThing(c, collection, {'name': 'Old'});
      await c.write([
        Edit(RecordKind.thing, id, {'v:name': 'New'}),
      ]);
      clock.now = wall.now;
      expect(c.clock.isAhead, isTrue);
      expect(await c.repairFutureStamps(), greaterThan(0));
      expect(c.clock.isAhead, isFalse);
      await pass(c, a);
      expect((await thingRow(a, id))!.title, 'New');
      final seqs = await c.db
          .customSelect(
            'SELECT count(*) n, count(DISTINCT seq) d FROM registers',
          )
          .getSingle();
      expect(seqs.data['n'], seqs.data['d']);
      await c.close();
    });

    test(
      'a repair keeps the order with stamps that are a little early',
      () async {
        // The first edits are 5 minutes early, and the delete is 35 minutes early.
        final clock = TestWall(DateTime.utc(2026, 12, 29, 13));
        final c = await openStore(clock);
        addTearDown(c.close);
        final collection = await addCollection(c);
        final edited = await addThing(c, collection, {'name': 'First'});
        final deleted = await addThing(c, collection, {'name': 'Gone'});
        clock.advance(const Duration(minutes: 30));
        await c.write([Edit.delete(RecordKind.thing, deleted)]);
        clock.now = DateTime.utc(2026, 12, 29, 12, 55);
        expect(await c.repairFutureStamps(), greaterThan(0));
        expect(c.clock.isAhead, isFalse);
        await c.write([
          Edit(RecordKind.thing, edited, {'v:name': 'Edited'}),
        ]);
        expect((await thingRow(c, edited))!.title, 'Edited');

        final other = await openStore(clock);
        addTearDown(other.close);
        await pass(c, other);
        expect((await thingRow(other, edited))!.title, 'Edited');
        expect((await thingRow(other, deleted))!.alive, isFalse);
      },
    );
  });

  test('a preview changes nothing', () async {
    final collection = await addCollection(a);
    await addThing(a, collection, {'name': 'One'});
    final batch = await a.readSince(0);
    final before = await b.fingerprint();
    final result = await b.previewMerge(batch.patches, batch.purges);
    expect(result.added, 3);
    expect(result.examples['added'], ['One']);
    expect(await b.fingerprint(), before);
    expect(b.lastSeq, 0);
  });

  test('a merge works after the old history is gone', () async {
    final collection = await addCollection(a);
    final id = await addThing(a, collection, {'name': 'One'});
    await pass(a, b);
    final cursor = a.lastSeq;
    wall.advance(const Duration(days: 400));
    await a.write([
      Edit(RecordKind.thing, id, {'v:name': 'A year later'}),
    ]);
    await a.compactHistory();
    expect(await a.db.select(a.db.changes).get(), hasLength(1));
    await pass(a, b, after: cursor);
    expect((await thingRow(b, id))!.title, 'A year later');
  });

  test('a store keeps its clock and its device after a restart', () async {
    final folder = await Directory.systemTemp.createTemp('kabinett');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/data.db');
    Future<Store> open() =>
        Store.open(KabinettDatabase(NativeDatabase(file)), wall: wall.call);
    final one = await open();
    await addCollection(one);
    final (device, last, seq) = (one.deviceId, one.clock.last, one.lastSeq);
    await one.close();
    wall.advance(const Duration(days: -30));
    final two = await open();
    expect((two.deviceId, two.lastSeq), (device, seq));
    expect(two.clock.next() > last, isTrue);
    await two.close();
  });

  test('an old app refuses the data of a newer app', () async {
    final folder = await Directory.systemTemp.createTemp('kabinett');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/data.db');
    final one = await Store.open(KabinettDatabase(NativeDatabase(file)));
    await one.db.customStatement('PRAGMA user_version = 99');
    await one.close();
    final bytes = file.readAsBytesSync();
    final db = KabinettDatabase(NativeDatabase(file));
    await expectLater(Store.open(db), throwsA(isA<NewerDatabaseException>()));
    await db.close();
    expect(file.readAsBytesSync(), bytes);
  });

  // The simulation prints the seed of a failure. Put that seed into the list
  // to keep it as a test.
  const saved = [1, 2, 3];
  test('writes at the same time keep their own order numbers', () async {
    final store = await openStore();
    addTearDown(store.close);
    final collection = await addCollection(store);
    await Future.wait([
      for (var i = 0; i < 30; i++)
        if (i % 5 == 4)
          // This write fails, and it must not move the others back.
          store
              .write([
                Edit(RecordKind.thing, 'not an id', {'v:name': '$i'}),
              ])
              .then((_) {}, onError: (_) {})
        else
          addThing(store, collection, {'name': '$i'}),
    ]);
    final rows = await store.db
        .customSelect('SELECT count(*) n, count(DISTINCT seq) d FROM registers')
        .getSingle();
    expect(rows.read<int>('d'), rows.read<int>('n'));
    final last = await store.db
        .customSelect('SELECT max(seq) m FROM registers')
        .getSingle();
    expect(last.read<int>('m'), store.lastSeq);
  });

  test('nothing takes back or erases the removal of a device', () async {
    final store = await openStore();
    addTearDown(store.close);
    final id = newId();
    await store.write([
      Edit(RecordKind.device, id, {'name': 'Old', 'removed': true}),
    ]);
    await store.write([
      Edit(RecordKind.device, id, {'removed': false}),
    ]);
    await store.purge([id]);
    final row = await store.db.select(store.db.devices).getSingle();
    expect(row.removed, isTrue);
  });

  for (final seed in [
    ...saved,
    for (var i = 0; i < 12; i++) Random().nextInt(1 << 31),
  ]) {
    test('random edits on four devices end the same, seed $seed', () async {
      final random = Random(seed);
      idSourceForTests = () =>
          derivedId(['$seed', '${random.nextInt(1 << 32)}']);
      addTearDown(() => idSourceForTests = null);
      final walls = [for (var i = 0; i < 4; i++) TestWall()];
      final stores = [for (final w in walls) await openStore(w)];
      addTearDown(() async {
        for (final store in stores) {
          await store.close();
        }
      });
      final collection = await addCollection(stores[0]);
      final things = <String>[];
      final copies = <String>[];
      final locations = <String>[];
      final tags = [newId(), newId()];
      // The last row that each device has from each other device.
      final cursors = [
        for (var i = 0; i < 4; i++) [0, 0, 0, 0],
      ];

      Future<void> sync(int from, int to, {bool whole = false}) async {
        final batch = await stores[from].readSince(
          cursors[to][from],
          exceptFrom: stores[to].deviceId,
          limit: whole ? 1 << 30 : 1 + random.nextInt(40),
        );
        final patches = [...batch.patches]..shuffle(random);
        // A lost answer: the data arrives, but the cursor does not move.
        final lost = !whole && random.nextInt(5) == 0;
        await stores[to].merge(
          patches,
          batch.purges,
          origin: stores[from].deviceId,
        );
        if (random.nextInt(4) == 0) {
          await stores[to].merge(patches, batch.purges);
        }
        if (!lost) cursors[to][from] = batch.last;
      }

      T any<T>(List<T> list) => list[random.nextInt(list.length)];
      for (var step = 0; step < 160; step++) {
        final i = random.nextInt(4);
        final store = stores[i];
        walls[i].advance(Duration(milliseconds: random.nextInt(3000)));
        final known = {
          for (final row in await store.db.select(store.db.records).get())
            row.id,
        };
        final myThings = things.where(known.contains).toList();
        final myCopies = copies.where(known.contains).toList();
        final myLocations = locations.where(known.contains).toList();
        switch (random.nextInt(12)) {
          case 0 || 1 when known.contains(collection):
            things.add(await addThing(store, collection, {'name': 'n$step'}));
          case 2 || 3 when myThings.isNotEmpty:
            await store.write([
              Edit(RecordKind.thing, any(myThings), {
                any(['v:name', 'v:number', 'tag:${any(tags)}']): any([
                  'x$step',
                  true,
                  false,
                ]),
              }),
            ]);
          case 4 when myThings.isNotEmpty:
            copies.add(await addCopy(store, any(myThings)));
          case 5 when myCopies.isNotEmpty:
            await store.write([
              Edit(RecordKind.copy, any(myCopies), {'notes': 'note $step'}),
            ]);
          case 6 when myThings.isNotEmpty:
            await store.write([Edit.delete(RecordKind.thing, any(myThings))]);
          case 7 when myThings.isNotEmpty && random.nextInt(3) == 0:
            await store.purge([any(myThings)]);
          case 8:
            final id = newId();
            locations.add(id);
            await store.write([
              Edit(RecordKind.location, id, {'name': 'l$step'}),
            ]);
          case 9 when myLocations.length > 1:
            await store.write([
              Edit(RecordKind.location, any(myLocations), {
                'parent': any(myLocations),
              }),
            ]);
          default:
            final to = (i + 1 + random.nextInt(3)) % 4;
            await sync(i, to);
        }
      }
      // The data passes along a line of devices, never directly from the
      // first to the last.
      for (final (from, to) in [
        (0, 1), (1, 2), (2, 3), (3, 2), (2, 1), (1, 0), //
        (0, 1), (1, 2), (2, 3),
      ]) {
        await sync(from, to, whole: true);
      }
      final prints = [for (final s in stores) await s.fingerprint()];
      expect(differences(prints), isEmpty, reason: 'seed $seed');
      final screens = <String>[];
      for (final store in stores) {
        final parts = <String>[];
        for (final table in ['things', 'copies', 'locations', 'thing_tags']) {
          final rows = await store.db
              .customSelect('SELECT * FROM $table ORDER BY 1, 2')
              .get();
          parts.addAll(rows.map((row) => jsonEncode(row.data)));
        }
        screens.add(parts.join('\n'));
      }
      expect(differences(screens), isEmpty, reason: 'seed $seed');
    });
  }
}
