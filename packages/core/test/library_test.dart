import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart' hide addCollection, addCopy, addThing;

const checklistId = '22222222-2222-4222-8222-222222222222';

ChecklistEntry entry(int n, {String? label, String? number}) => ChecklistEntry(
  id: '33333333-3333-4333-8333-${'$n'.padLeft(12, '0')}',
  label: label ?? 'Card $n',
  number: number ?? '$n',
  values: {'name': label ?? 'Card $n', 'number': number ?? '$n'},
);

Checklist checklist(List<ChecklistEntry> entries, {int version = 1}) =>
    Checklist(
      id: checklistId,
      version: version,
      name: 'First set',
      typeId: cardTypeId,
      entries: entries,
    );

void main() {
  late TestWall wall;
  late Store store;
  late Library library;
  late String cards;

  setUp(() async {
    wall = TestWall();
    store = await openStore(wall);
    library = Library(store);
    cards = await library.addCollection(cardType(), 'Cards');
    wall.advance();
  });
  tearDown(() => store.close());

  Future<Map<String, Object?>> valuesOf(String id) async {
    final found = await store.db
        .queryThings(ThingQuery(collectionId: cards))
        .get();
    return found.singleWhere((thing) => thing.id == id).values;
  }

  TypeDef changed(void Function(Map<String, Object?> json) change) {
    final json = typeJson();
    change(json);
    return TypeDef.fromJson(json);
  }

  List<Object?> fields(Map<String, Object?> json) =>
      json['thingFields']! as List<Object?>;

  group('a change of a type', () {
    test('adds a field that is empty on each item', () async {
      final id = await library.addThing(cards, {'name': 'A'});
      final next = changed(
        (json) =>
            fields(json)
                .add({'key': 'artist', 'label': 'Artist', 'kind': 'text'}),
      );
      final preview = await library.previewType(next);
      expect(preview.added.single.key, 'artist');
      await library.applyType(next);
      expect((await valuesOf(id)).containsKey('artist'), isFalse);
      await library.editThing(id, {'artist': 'B'});
      expect((await valuesOf(id))['artist'], 'B');
    });

    test('renames a label and moves no data', () async {
      final id = await library.addThing(cards, {'name': 'A', 'number': '7'});
      final next = changed(
        (json) => (fields(json)[2]! as Map)['label'] = 'Card number',
      );
      expect((await library.previewType(next)).relabelled.single.key, 'number');
      await library.applyType(next);
      expect((await valuesOf(id))['number'], '7');
    });

    test('hides a removed field and brings the values back', () async {
      final id = await library.addThing(cards, {'name': 'A', 'power': 5});
      final next = changed(
        (json) =>
            json['thingFields'] = fields(json)
                .where((f) => !['power', 'double'].contains((f! as Map)['key']))
                .toList(),
      );
      final preview = await library.previewType(next);
      expect(preview.removed.map((f) => f.key), ['power', 'double']);
      await library.applyType(next);
      final hidden = (await library.type(cardTypeId))!;
      expect(hidden.visibleThingFields.map((f) => f.key), [
        'name', 'set_name', 'number', 'variant', 'language', //
      ]);
      await library.applyType(cardType());
      expect((await valuesOf(id))['power'], 5);
    });

    test('converts what fits and keeps the original of the rest', () async {
      final good = await library.addThing(cards, {'name': 'A', 'number': '12'});
      final bad = await library.addThing(cards, {
        'name': 'B',
        'number': 'TG12',
      });
      final next = changed(
        (json) => fields(json)[2] = {
          'key': 'number',
          'label': 'Number',
          'kind': 'number',
        },
      );
      final conversion = (await library.previewType(next)).conversions.single;
      expect(conversion.converted, 1);
      expect(conversion.kept, 1);
      expect(conversion.examples, ['TG12']);
      expect((await valuesOf(good))['number'], '12');
      await library.applyType(next);
      expect((await valuesOf(good))['number'], 12);
      expect((await valuesOf(bad))['number'], 'TG12');
      await library.applyType(cardType());
      expect((await valuesOf(good))['number'], '12');
      expect((await valuesOf(bad))['number'], 'TG12');
    });

    test('of a choice keeps an old option that is gone', () async {
      final id = await library.addThing(cards, {
        'name': 'A',
        'variant': 'Holo',
      });
      final next = changed(
        (json) => (fields(json)[3]! as Map)['options'] = ['Normal', 'Foil'],
      );
      final conversion = (await library.previewType(next)).conversions.single;
      expect(conversion.kept, 1);
      await library.applyType(next);
      expect((await valuesOf(id))['variant'], 'Holo');
    });

    test('on two devices gives the same type', () async {
      final other = await openStore(wall);
      await pass(store, other);
      final id = await library.addThing(cards, {'name': 'A', 'power': 4});
      await library.applyType(
        changed(
          (json) =>
              fields(json)
                  .add({'key': 'artist', 'label': 'Artist', 'kind': 'text'}),
        ),
      );
      wall.advance();
      await Library(other).applyType(
        changed(
          (json) =>
              fields(json)
                  .add({'key': 'foil', 'label': 'Foil', 'kind': 'yes_no'}),
        ),
      );
      await pass(store, other);
      await pass(other, store);
      expect(await store.fingerprint(), await other.fingerprint());
      final keys = (await library.type(cardTypeId))!.visibleThingFields
          .map((field) => field.key)
          .toSet();
      expect(keys, containsAll(<String>['artist', 'foil', 'power']));
      expect((await valuesOf(id))['power'], 4);
      await other.close();
    });
  });

  group('a duplicate', () {
    const same = {'set_name': 'Base', 'number': '4', 'language': 'English'};

    test('is the same item, but not a different variant or language', () async {
      final id = await library.addThing(cards, {
        'name': 'A',
        'variant': 'Holo',
        ...same,
      });
      Future<int> count(Map<String, Object?> values) async =>
          (await library.duplicatesOf(cards, values)).length;
      expect(await count({'name': 'a', 'variant': 'Holo', ...same}), 1);
      expect(
        await count({'variant': 'Holo', ...same, 'set_name': ' BASE '}),
        1,
      );
      expect(await count({'variant': 'Normal', ...same}), 0);
      expect(
        await count({'variant': 'Holo', ...same, 'language': 'Japanese'}),
        0,
      );
      expect(
        await library.duplicatesOf(cards, {
          'variant': 'Holo',
          ...same,
        }, except: id),
        isEmpty,
      );
    });

    test('needs identity fields', () async {
      final json = typeJson()
        ..['id'] = '44444444-4444-4444-8444-444444444444'
        ..['identity'] = <String>[];
      final plain = await library.addCollection(TypeDef.fromJson(json), 'P');
      await library.addThing(plain, {'name': 'A', ...same});
      expect(
        await library.duplicatesOf(plain, {'name': 'A', ...same}),
        isEmpty,
      );
    });

    test('is not there after the item goes to the trash', () async {
      final id = await library.addThing(cards, {'name': 'A', ...same});
      await store.write([Edit.delete(RecordKind.thing, id)]);
      expect(
        await library.duplicatesOf(cards, {'name': 'A', ...same}),
        isEmpty,
      );
    });
  });

  group('a checklist', () {
    test('has the same ids on two devices', () async {
      final other = await openStore(wall);
      await pass(store, other);
      final list = checklist([entry(1), entry(2)]);
      final here = await library.installChecklist(cards, list);
      final there = await Library(other).installChecklist(cards, list);
      expect(here, there);
      await pass(store, other);
      await pass(other, store);
      expect((await library.watchEntries(here).first).length, 2);
      await other.close();
    });

    test('gets an entry back after the user erased it', () async {
      final both = [entry(1), entry(2)];
      final set = await library.installChecklist(cards, checklist(both));
      // Each round erases the entry one more time.
      for (var version = 2; version < 6; version += 2) {
        wall.advance();
        await library.installChecklist(
          cards,
          checklist([entry(1)], version: version),
        );
        await store.purge([
          for (final row in await store.db.select(store.db.setEntries).get())
            if (!row.alive) row.id,
        ]);
        await library.installChecklist(
          cards,
          checklist(both, version: version + 1),
        );
        expect(await library.watchEntries(set).first, hasLength(2));
      }
    });

    test('update keeps an owned item of a removed entry', () async {
      final set = await library.installChecklist(
        cards,
        checklist([entry(1), entry(2)]),
      );
      final first = (await library.watchEntries(set).first).first;
      await library.markEntry(first.row.id);
      final next = checklist([
        entry(2, label: 'Card two'),
        entry(3),
      ], version: 2);
      final changes = await library.previewChecklist(set, next);
      expect(changes.added.single.label, 'Card 3');
      expect(changes.changed.single.label, 'Card two');
      expect(changes.removed.single.label, 'Card 1');
      wall.advance();
      expect(await library.installChecklist(cards, next), set);
      final labels = [
        for (final each in await library.watchEntries(set).first)
          each.row.label,
      ];
      expect(labels, ['Card two', 'Card 3']);
      final owned = await store.db
          .queryThings(
            ThingQuery(collectionId: cards, quick: QuickFilter.owned),
          )
          .get();
      expect(owned.single.title, 'Card 1');
    });

    test('from a set says nothing about what the user owns', () async {
      final set = await library.addSet(
        cards,
        'My set',
        entries: [entry(1), entry(2)],
      );
      final state = (await library.watchEntries(set).first).first;
      await library.markEntry(state.row.id);
      final row = (await library.watchEntries(set).first).first.row;
      final copy = (await library.copiesOf(row.thingId!)).single;
      await library.editCopy(copy.id, {
        'notes': 'secret note',
        'condition': 'Mint',
        'paid': const Money(500, 'EUR').toJson(),
      });
      final text = (await library.checklistOf(set)).toFileText();
      for (final hidden in [
        'secret', 'Mint', 'EUR', row.thingId!, copy.id, 'copies', 'owned', //
      ]) {
        expect(text, isNot(contains(hidden)));
      }
      expect(Checklist.parse(text).entries.length, 2);
    });

    test('connects with items that the user has already', () async {
      await library.addThing(cards, {'name': 'Card 2', 'number': '2'});
      final set = await library.installChecklist(
        cards,
        checklist([entry(1), entry(2)]),
      );
      expect((await library.watchEntries(set).first).map((e) => e.owned), [
        false,
        true,
      ]);
      await library.addThing(cards, {'name': 'Card 1', 'number': '1'});
      final progress = (await library.watchProgress().first)[set]!;
      expect((progress.owned, progress.total), (2, 2));
    });

    group('without a set name finds an item', () {
      Future<List<bool>> owned(List<ChecklistEntry> entries) async {
        final set = await library.addSet(cards, 'Typed', entries: entries);
        return [
          for (final each in await library.watchEntries(set).first) each.owned,
        ];
      }

      ChecklistEntry typed(String label, [String? number]) =>
          ChecklistEntry(id: newId(), label: label, number: number);

      setUp(
        () => library.addThing(cards, {
          'name': 'River Fox',
          'set_name': 'Harbour',
          'number': '007/120',
        }),
      );

      test('by the title and the number', () async {
        expect(
          await owned([
            typed('river fox', '7'),
            typed('River Fox', '8'),
            typed('River Fox'),
            typed('Stone Heron', '7'),
          ]),
          [true, false, false, false],
        );
      });

      test('only when one item fits', () async {
        await library.addThing(cards, {
          'name': 'River Fox',
          'set_name': 'Lights',
          'number': '7',
        });
        expect(await owned([typed('River Fox', '7')]), [false]);
      });

      test('and not when another value is different', () async {
        final entry = ChecklistEntry(
          id: newId(),
          label: 'River Fox',
          number: '7',
          values: const {'set_name': 'Lights'},
        );
        expect(await owned([entry]), [false]);
      });
    });
  });

  group('a mark on a set entry', () {
    late String set;
    late String id;
    setUp(() async {
      set = await library.installChecklist(cards, checklist([entry(1)]));
      id = (await library.watchEntries(set).first).single.row.id;
    });

    Future<EntryState> state() async =>
        (await library.watchEntries(set).first).single;

    test('goes on, off, and on again', () async {
      for (var i = 0; i < 3; i++) {
        wall.advance();
        await library.markEntry(id);
        expect((await state()).copies, 1);
        wall.advance();
        expect(await library.unmarkEntry(id), UnmarkResult.done);
        expect((await state()).copies, 0);
        expect(
          await store.db.queryThings(ThingQuery(collectionId: cards)).get(),
          isEmpty,
        );
      }
    });

    test('asks before it removes details', () async {
      await library.markEntry(id);
      final copy = (await library.copiesOf((await state()).row.thingId!)).first;
      wall.advance();
      await library.editCopy(copy.id, {'condition': 'Mint'});
      expect(await library.unmarkEntry(id), UnmarkResult.hasDetails);
      expect((await state()).copies, 1);
      expect(await library.unmarkEntry(id, force: true), UnmarkResult.done);
      expect((await state()).copies, 0);
    });

    test('works again after a purge', () async {
      await library.markEntry(id);
      final first = (await state()).row.thingId!;
      await store.purge([first]);
      wall.advance();
      await library.markEntry(id);
      expect((await state()).copies, 1);
      expect((await state()).row.thingId, isNot(first));
    });

    test('on two devices gives one thing with one copy', () async {
      final other = await openStore(wall);
      await pass(store, other);
      await library.markEntry(id);
      wall.advance();
      await Library(other).markEntry(id);
      await pass(store, other);
      await pass(other, store);
      for (final each in [store, other]) {
        final found = await each.db
            .queryThings(ThingQuery(collectionId: cards))
            .get();
        expect(found.single.copies, 1);
      }
      expect(await store.fingerprint(), await other.fingerprint());
      await other.close();
    });
  });

  group('a search', () {
    late String a;
    late String b;
    setUp(() async {
      a = await library.addThing(cards, {
        'name': 'Pokémon Trainer',
        'number': '9',
        'power': 10,
        'variant': 'Holo',
      }, copies: 2);
      b = await library.addThing(
        cards,
        {'name': 'Zebra 100%', 'number': '10', 'power': 200},
        copies: 0,
        wanted: true,
      );
      await library.addThing(cards, {'name': 'Moth', 'number': 'X1'});
    });

    Future<List<String>> find(ThingQuery query) async => [
      for (final thing in await store.db.queryThings(query).get()) thing.title,
    ];

    test('finds the start of a word without accents', () async {
      expect(await find(const ThingQuery(text: 'pokem')), ['Pokémon Trainer']);
      expect(await find(const ThingQuery(text: 'train POK')), [
        'Pokémon Trainer',
      ]);
      expect(await find(const ThingQuery(text: '"; DROP')), isEmpty);
      expect((await find(const ThingQuery(text: ' * '))).length, 3);
    });

    test('has the quick filters', () async {
      Future<List<String>> quick(QuickFilter filter) =>
          find(ThingQuery(quick: filter));
      expect(await quick(QuickFilter.owned), ['Moth', 'Pokémon Trainer']);
      expect(await quick(QuickFilter.wanted), ['Zebra 100%']);
      expect(await quick(QuickFilter.duplicate), ['Pokémon Trainer']);
      expect(await quick(QuickFilter.lent), isEmpty);
      final copy = (await library.copiesOf(a)).first.id;
      await library.lend(copy, borrower: 'Ana', date: '2026-12-01');
      expect(await quick(QuickFilter.lent), ['Pokémon Trainer']);
      await library.addPhoto(copy, RecordKind.copy, 'a' * 64);
      expect(await quick(QuickFilter.missingPhoto), ['Moth', 'Zebra 100%']);
    });

    test('filters by a field', () async {
      Future<List<String>> by(String key, FilterOp op, [Object? value]) =>
          find(ThingQuery(filters: [FieldFilter(key, op, value)]));
      expect(await by('power', FilterOp.atLeast, 50), ['Zebra 100%']);
      expect(await by('power', FilterOp.atMost, 50), ['Pokémon Trainer']);
      expect(await by('variant', FilterOp.equals, 'holo'), ['Pokémon Trainer']);
      expect(await by('name', FilterOp.contains, '0%'), ['Zebra 100%']);
      expect(await by('power', FilterOp.isEmpty), ['Moth']);
      expect(await by('variant', FilterOp.isNotEmpty), ['Pokémon Trainer']);
    });

    test('sorts numbers in text as numbers', () async {
      expect(await find(const ThingQuery(sort: 'number')), [
        'Pokémon Trainer',
        'Zebra 100%',
        'Moth',
      ]);
    });

    test('is a saved view that reads itself again', () async {
      final query = ThingQuery(
        text: 'x',
        quick: QuickFilter.wanted,
        filters: const [FieldFilter('power', FilterOp.atLeast, 3)],
        sort: 'power',
        descending: true,
        table: true,
      );
      final again = ThingQuery.fromJson(query.toJson());
      expect(again.toJson(), query.toJson());
      expect(ThingQuery.fromJson({'sort': "a'; --"}).sort, sortByTitle);
      expect(ThingQuery.fromJson('text').isPlain, isTrue);
    });

    test('finds a part of a name without spaces', () async {
      for (final (name, typed) in const [
        ('青眼白龍', '白龍'),
        ('青眼白龍', '青 龍'),
        ('青眼白龍 LOB-001', 'lob 白'),
        ('ブルーアイズ・ホワイト・ドラゴン', 'アイズ'),
        ('리자몽', '자몽'),
        ('𠮷野家', '野家'),
        ('𠮷野家', '𠮷'),
        ('हिन्दी किताब', 'हिन्दी'),
        ('Straße', 'STRASSE'),
        ('Straße', 'straß'),
        ('Ænima', 'aenima'),
        ('Øresund', 'oresund'),
        ('Łódź', 'lodz'),
        ('Flabébé', 'Flabe\u0301be'),
      ]) {
        final id = await library.addThing(cards, {'name': name});
        expect(await find(ThingQuery(text: typed)), [name], reason: typed);
        await store.purge([id]);
      }
      // The signs must be next to each other.
      await library.addThing(cards, {'name': '青眼白龍'});
      expect(await find(const ThingQuery(text: '青龍')), isEmpty);
    });

    test('finds a tag and a location', () async {
      final tag = await library.tag('Favourite');
      expect(await library.tag(' favourite '), tag);
      await library.setTag([a, b], tag, true);
      expect((await find(ThingQuery(tagId: tag))).length, 2);
      await library.setTag([b], tag, false);
      expect(await find(ThingQuery(tagId: tag)), ['Pokémon Trainer']);
      final room = await library.addLocation('Room');
      final box = await library.addLocation('Box', parent: room);
      final copy = (await library.copiesOf(a)).first.id;
      await library.editCopy(copy, {'location': box});
      expect(await find(ThingQuery(locationId: box)), ['Pokémon Trainer']);
      expect(await library.moveLocation(room, box), isFalse);
      final all = {
        for (final row in await store.db.select(store.db.locations).get())
          row.id: row,
      };
      expect(Library.pathOf(box, all), ['Room', 'Box']);
    });
  });

  test('the trash says what comes back with a copy', () async {
    final id = await library.addThing(cards, {'name': 'A'});
    final copy = (await library.copiesOf(id)).single.id;
    Future<List<String>> trash() async => [
      for (final row in await library.trash().get())
        '${row.kind.name}: ${row.also.join(', ')}',
    ];
    await store.write([Edit.delete(RecordKind.copy, copy)]);
    expect(await trash(), ['copy: ']);
    wall.advance();
    await store.write([Edit.delete(RecordKind.collection, cards)]);
    expect(await trash(), ['collection: ', 'copy: Cards']);
    wall.advance();
    await store.write([Edit.restore(RecordKind.copy, copy)]);
    expect(await trash(), isEmpty);
  });

  test(
    'the trash holds the deleted item, and undo brings a value back',
    () async {
      final id = await library.addThing(cards, {'name': 'A', 'power': 1});
      wall.advance();
      await library.editThing(id, {'power': 2});
      final change = await (store.db.select(
        store.db.changes,
      )..where((c) => c.recordId.equals(id) & c.field.equals('v:power'))).get();
      wall.advance();
      await library.undo(change.last);
      expect((await valuesOf(id))['power'], 1);
      await store.write([Edit.delete(RecordKind.thing, id)]);
      final trash = await library.trash().get();
      expect(trash.single.title, 'A');
      expect(trash.single.id, id);
    },
  );
}
