import 'dart:convert';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

CsvTable table(String text) => CsvTable.read(utf8.encode(text));

const euro = CsvOptions(currency: 'EUR');

void main() {
  late Store store;
  late Library library;
  late String collection;

  setUp(() async {
    store = await openStore();
    library = Library(store);
    collection = await library.addCollection(cardType(), 'Cards');
  });
  tearDown(() => store.close());

  Future<CsvPlan> plan(
    String text, {
    CsvMap? map,
    CsvOptions options = euro,
  }) async {
    final file = table(text);
    return CsvPlan.make(
      library,
      collection,
      file,
      map ?? CsvMap.guess(cardType(), file.headers),
      options,
    );
  }

  Future<List<ThingSummary>> things() =>
      store.db.queryThings(ThingQuery(collectionId: collection)).get();

  test('The reader accepts the files of different programs', () {
    const text = 'Name;Number\r\n"A; b";"=""007"""\r\n;\r\n';
    final semicolons = table('\ufeff$text');
    expect(semicolons.headers, ['Name', 'Number']);
    expect(semicolons.rows, [
      ['A; b', '007'],
    ]);
    final wide = Uint8List.fromList([
      0xff, 0xfe, //
      for (final unit in 'Name\tNumber\né\t1'.codeUnits) ...[
        unit & 0xff,
        unit >> 8,
      ],
    ]);
    expect(CsvTable.read(wide).rows.single, ['é', '1']);
    expect(CsvTable.read(latin1.encode('Name,X\né,1')).rows.single.first, 'é');
    for (final bad in ['', 'Name', 'PK\u0003\u0004']) {
      expect(() => table(bad), throwsA(isA<InvalidFileException>()));
    }
  });

  test('A text that is too long is a problem of its row', () async {
    final json = typeJson();
    (json['thingFields']! as List<Object?>).add({
      'key': 'page',
      'label': 'Page',
      'kind': 'link',
    });
    final type = TypeDef.fromJson({...json, 'id': newId()});
    final pages = await library.addCollection(type, 'Pages');
    final long = 'x' * 200001;
    final file = table(
      'Name,Page,Location\nA,https://a.example/$long,Box\n'
      'B,https://a.example/b,$long\nC,https://a.example/c,Box\n',
    );
    final result = await CsvPlan.make(
      library,
      pages,
      file,
      CsvMap.guess(type, file.headers),
      euro,
    );
    expect(result.problems.map((each) => (each.column, each.reason)), [
      ('Page', 'This text is too long'),
      ('Location', 'This text is too long'),
    ]);
    await result.apply();
    final names = await store.db
        .queryThings(ThingQuery(collectionId: pages))
        .get();
    expect(names.map((each) => each.title), contains('C'));
    expect(
      (await store.db.select(store.db.locations).get()).single.name,
      'Box',
    );
  });

  test('An export of a collection imports again with no change', () async {
    final shelf = await library.addLocation('Room');
    final box = await library.addLocation('Box, 1', parent: shelf);
    final id = await library.addThing(collection, {
      'name': '=cmd|"x"',
      'set_name': 'Base',
      'number': '1',
      'power': -0.0 + 5,
    });
    final first = (await library.copiesOf(id)).single.id;
    await library.editCopy(first, {
      'condition': 'Mint',
      'paid': const Money(1250, 'JPY').toJson(),
      'acquired': '2026-01',
      'location': box,
      'notes': '-5 "quoted"\nline',
      'v:grade': 9.5,
    });
    await library.addValue(first, const Money(99, 'EUR'), date: '2026-02-01');
    await library.addCopy(id);
    await library.setTag([id], await library.tag('Best'), true);
    await library.addThing(
      collection,
      {'name': 'Wish'},
      copies: 0,
      wanted: true,
    );

    final text = await exportCsv(library, collection);
    final file = table(text);
    expect(file.rows, hasLength(3));
    expect(text, contains("'=cmd"));
    expect(text, contains("'-5"));
    final again = await plan(text);
    expect(again.problems, isEmpty);
    expect(again.count(CsvAction.unchanged), 3);
    expect(again.isEmpty, isTrue);

    // The same file fills a second, empty collection.
    final other = await library.addCollection(cardType(), 'Other');
    final copy = await CsvPlan.make(
      library,
      other,
      file,
      CsvMap.guess(cardType(), file.headers),
      euro,
    );
    await copy.apply();
    final second = await exportCsv(library, other);
    List<List<String>> body(String text) {
      final parsed = table(text);
      final skip = {
        parsed.headers.indexOf('Thing id'),
        parsed.headers.indexOf('Copy id'),
      };
      return [
        for (final row in parsed.rows)
          [
            for (final (i, cell) in row.indexed)
              if (!skip.contains(i)) cell,
          ],
      ]..sort((a, b) => '$a'.compareTo('$b'));
    }

    expect(body(second), body(text));
  });

  test('A column can multiply its numbers', () async {
    final map = CsvMap.fromJson({
      'id': 'x',
      'name': 'X',
      'typeId': cardTypeId,
      'needs': ['Name'],
      'columns': [
        {'column': 'Name', 'to': 'name'},
        {'column': 'Score', 'to': 'power', 'scale': 0.5},
      ],
    });
    final result = await plan('Name,Score\nA,7\nB,\nC,x\n', map: map);
    expect(result.problems.single.line, 4);
    await result.apply();
    final a = (await things()).first;
    expect((await library.thing(a.id))!.fieldValues, contains('3.5'));
  });

  test('A changed export changes only that item', () async {
    final id = await library.addThing(collection, {
      'name': 'Old',
      'set_name': 'Base',
    });
    await library.addThing(collection, {'name': 'Stay'});
    final text = await exportCsv(library, collection);
    final next = await plan(text.replaceFirst('Old', 'New'));
    expect(next.count(CsvAction.change), 1);
    expect(next.count(CsvAction.unchanged), 1);
    await next.apply();
    expect((await library.thing(id))!.title, 'New');
    expect(await things(), hasLength(2));
  });

  test('Rows with the same identity become copies of one item', () async {
    final result = await plan(
      'Name,Set,Number,Quantity,Price\n'
      'A,Base,1,2,1.50\n'
      'A,BASE,1,1,2\n'
      'B,Base,2,0,\n',
    );
    expect(result.count(CsvAction.add), 2);
    expect(result.count(CsvAction.copyOfRow), 1);
    expect(result.newCopies, 3);
    await result.apply();
    final all = await things();
    expect(all.map((t) => (t.title, t.copies)), [('A', 3), ('B', 0)]);
    final paid = [
      for (final copy in await library.copiesOf(all.first.id)) copy.paidMinor,
    ];
    expect(paid.toSet(), {150, 200});
  });

  test('An item that exists is skipped, or it gets a copy', () async {
    await library.addThing(collection, {
      'name': 'A',
      'set_name': 'Base',
      'number': '1',
    });
    const text = 'Name,Set,Number\nA,Base,1\nNew,Base,2\n';
    final skip = await plan(text);
    expect(skip.count(CsvAction.skip), 1);
    expect(skip.count(CsvAction.add), 1);
    final add = await plan(
      text,
      options: const CsvOptions(
        currency: 'EUR',
        existing: CsvExisting.addCopies,
      ),
    );
    expect(add.count(CsvAction.addToExisting), 1);
    await add.apply();
    expect((await things()).first.copies, 2);
  });

  test('An item on the wishlist gets the copy of the file', () async {
    await library.addThing(
      collection,
      {'name': 'A', 'set_name': 'Base', 'number': '1'},
      copies: 0,
      wanted: true,
    );
    final result = await plan('Name,Set,Number\nA,Base,1\n');
    await result.apply();
    final thing = (await things()).single;
    expect((thing.copies, thing.wanted), (1, false));
  });

  test('A bad row fails with its line, column, value, and reason', () async {
    const text =
        'Name,Power,Date acquired,Price,Quantity\n'
        'Good,5,2020/10/25,1,1\n'
        'Bad,much,yesterday,free,-1\n'
        ',5,,,\n';
    final result = await plan(text);
    expect(result.count(CsvAction.add), 1);
    expect(result.count(CsvAction.fail), 2);
    expect(
      result.problems.map((p) => (p.line, p.column, p.value)),
      containsAll([
        (3, 'Power', 'much'),
        (3, 'Date acquired', 'yesterday'),
        (3, 'Price', 'free'),
        (3, 'Quantity', '-1'),
        (4, 'Name', ''),
      ]),
    );
    expect(result.problemFile(), contains("'-1"));
    final loose = await plan(
      text,
      options: const CsvOptions(currency: 'EUR', leaveOutBadValues: true),
    );
    expect(loose.count(CsvAction.add), 2);
    expect(loose.count(CsvAction.fail), 1);
    expect(loose.problems, isNotEmpty);
  });

  test('A map replaces text, and the first column with a value wins', () async {
    final map = CsvMap.fromJson({
      'id': 'test',
      'name': 'Test app',
      'typeId': cardTypeId,
      'needs': ['Shelf', 'Main'],
      'columns': [
        {'column': 'Main', 'to': 'name'},
        {'column': 'Second', 'to': 'name'},
        {
          'column': 'Foil',
          'to': 'variant',
          'replace': {'foil': 'Holo', '*': 'Normal'},
        },
        {
          'column': 'Shelf',
          'to': '_wanted',
          'replace': {'to-read': 'yes', '*': ''},
        },
        {
          'column': 'Stars',
          'to': 'power',
          'replace': {'0': ''},
        },
        {'column': 'Owned', 'to': '_quantity'},
        {'column': 'Place', 'to': '_location'},
      ],
    });
    const text =
        'Main,Second,Foil,Shelf,Stars,Owned,Place\n'
        'A,X,FOIL,to-read,0,0,Box / 1\n'
        ',B,none,read,3,0,box / 2\n';
    expect(map.fits(table(text).headers), isTrue);
    expect(map.fits(['Shelf']), isFalse);
    final result = await plan(
      text,
      map: map,
      options: const CsvOptions(currency: 'EUR', copyForEach: true),
    );
    await result.apply();
    final [a, b] = await things();
    expect((a.title, a.wanted, a.copies), ('A', true, 0));
    expect(a.values, containsPair('variant', 'Holo'));
    expect(a.values['power'], isNull);
    expect((b.title, b.wanted, b.copies), ('B', false, 1));
    expect(b.values, containsPair('variant', 'Normal'));
    expect(b.values, containsPair('power', 3));
    // The wished item has no copy, so only the place of B exists.
    final names = await store.db.select(store.db.locations).get();
    expect(names.map((l) => l.name).toSet(), {'box', '2'});
  });

  test('A stop in the middle saves nothing', () async {
    final rows = [for (var i = 0; i < 500; i++) 'Item $i,$i'];
    final result = await plan('Name,Number\n${rows.join('\n')}\n');
    final cancel = Cancel();
    await expectLater(
      result.apply(
        cancel: cancel,
        onProgress: (part) {
          if (part > 0.5) cancel.stop();
        },
      ),
      throwsA(isA<CancelledException>()),
    );
    expect(await things(), isEmpty);
  });

  test('An import completes the entries of a set', () async {
    final set = await library.addSet(
      collection,
      'Base',
      entries: [
        const ChecklistEntry(
          id: '22222222-2222-4222-8222-222222222222',
          label: 'A',
          values: {'name': 'A', 'set_name': 'Base', 'number': '1'},
        ),
      ],
    );
    await (await plan('Name,Set,Number\nA,Base,1\n')).apply();
    final entries = await library.watchEntries(set).first;
    expect(entries.single.owned, isTrue);
  });

  test('A text that starts with the mark of a formula stays', () async {
    const names = ["'-5", "'=a", "''@b", '-5', "'90s"];
    for (final name in names) {
      await library.addThing(collection, {'name': name});
    }
    final text = await exportCsv(library, collection);
    final file = table(text);
    final again = await plan(text);
    expect(again.count(CsvAction.unchanged), names.length);
    expect([for (final row in file.rows) row[2]], unorderedEquals(names));
  });

  /// The export of the collection, with a change in the cells of some columns.
  Future<String> edited(Map<String, String> cells) async {
    final file = table(await exportCsv(library, collection));
    String line(List<String> row) =>
        row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(',');
    return [
      line(file.headers),
      for (final row in file.rows)
        line([
          for (final (i, cell) in row.indexed) cells[file.headers[i]] ?? cell,
        ]),
    ].join('\n');
  }

  test('A bad value that is left out does not erase the old value', () async {
    final id = await library.addThing(
      collection,
      {'name': 'A', 'power': 5},
      wanted: true,
      copyFields: {
        'paid': const Money(1250, 'EUR').toJson(),
        'acquired': '2020-01-02',
        'v:grade': 9,
        'notes': 'Old',
      },
    );
    const loose = CsvOptions(currency: 'EUR', leaveOutBadValues: true);
    final result = await plan(
      await edited({
        'Power': 'five',
        'Price paid': 'about 12',
        'Date acquired': 'yesterday',
        'Grade': 'good',
        'On the wishlist': 'perhaps',
        'Notes': '',
      }),
      options: loose,
    );
    expect(result.problems, hasLength(5));
    await result.apply();
    final thing = (await library.thing(id))!;
    expect(jsonDecode(thing.fieldValues), containsPair('power', 5));
    expect(thing.wanted, isTrue);
    final copy = (await library.copiesOf(id)).single;
    expect((copy.paidMinor, copy.acquired), (1250, '2020-01-02'));
    expect(jsonDecode(copy.fieldValues), containsPair('grade', 9));
    // An empty cell still erases its value.
    expect(copy.notes, '');
  });

  test('The reader skips a line that names the separator', () {
    for (final line in ['"sep=,"\r\n', 'sep=,\n', '"SEP=,"\n']) {
      final file = table('${line}Name,Number\nA;b,1\n');
      expect(file.headers, ['Name', 'Number'], reason: line);
      expect(file.rows.single, ['A;b', '1'], reason: line);
    }
    expect(table('"sep=|"\nName|X\nA,b|1\n').rows.single, ['A,b', '1']);
  });

  test('The reader knows the signs of Excel on Windows', () {
    final file = CsvTable.read(
      Uint8List.fromList([
        ...ascii.encode('Name;Price\nCollector'),
        0x92,
        ...ascii.encode('s '),
        0x8a,
        0xe9,
        ...ascii.encode(';'),
        0x80,
        ...ascii.encode('12,50\n'),
      ]),
    );
    expect(file.rows.single, ['Collector\u2019s \u0160\u00e9', '\u20ac12,50']);
  });

  /// Imports an export of the collection into a new, empty collection.
  Future<String> copyOfAll() async {
    final file = table(await exportCsv(library, collection));
    final other = await library.addCollection(cardType(), 'Other');
    final result = await CsvPlan.make(
      library,
      other,
      file,
      CsvMap.guess(cardType(), file.headers),
      euro,
    );
    expect(result.problems, isEmpty);
    await result.apply();
    return other;
  }

  test('Two items with one identity stay two items', () async {
    const same = {
      'set_name': 'Base',
      'number': '1',
      'variant': 'Holo',
      'language': 'English',
    };
    final a = await library.addThing(collection, {'name': 'A', ...same});
    await library.addCopy(a);
    await library.addThing(collection, {'name': 'B', ...same});
    final other = await copyOfAll();
    final made = await store.db
        .queryThings(ThingQuery(collectionId: other))
        .get();
    expect(made.map((t) => (t.title, t.copies)), [('A', 2), ('B', 1)]);
    // An item that was there before the import is still the same item.
    final file = table(await exportCsv(library, collection));
    final again = await CsvPlan.make(
      library,
      other,
      file,
      CsvMap.guess(cardType(), file.headers),
      euro,
    );
    expect(again.count(CsvAction.skip), 3);
  });

  test('An item with a copy stays on the wishlist', () async {
    final id = await library.addThing(collection, {'name': 'A'});
    await library.addCopy(id);
    await store.write([
      Edit(RecordKind.thing, id, {'wanted': true}),
    ]);
    final other = await copyOfAll();
    final thing =
        (await store.db.queryThings(ThingQuery(collectionId: other)).get())
            .single;
    expect((thing.copies, thing.wanted), (2, true));
  });

  /// The export of the collection without some columns.
  Future<String> without(Set<String> columns) async {
    final file = table(await exportCsv(library, collection));
    return [
      for (final row in [file.headers, ...file.rows])
        [
          for (final (i, cell) in row.indexed)
            if (!columns.contains(file.headers[i]))
              '"${cell.replaceAll('"', '""')}"',
        ].join(','),
    ].join('\n');
  }

  test('A file without the copy ids adds no copy', () async {
    final one = await library.addThing(
      collection,
      {'name': 'One'},
      copyFields: {'condition': 'Mint'},
    );
    final two = await library.addThing(
      collection,
      {'name': 'Two'},
      copyFields: {'condition': 'Mint'},
    );
    await library.addCopy(two, fields: {'condition': 'Played'});
    final text = await without({'Copy id'});
    final same = await plan(text);
    expect((same.newCopies, same.isEmpty), (0, true));
    expect(same.problems, isEmpty);

    // The one copy of an item can change. Of two copies, no one is the right
    // one.
    final next = await plan(text.replaceAll('Mint', 'Poor'));
    expect(next.newCopies, 0);
    expect(next.count(CsvAction.fail), 0);
    expect(next.problems.single.column, 'Copy id');
    await next.apply();
    expect((await library.copiesOf(one)).single.condition, 'Poor');
    expect((await library.copiesOf(two)).map((c) => c.condition).toSet(), {
      'Mint',
      'Played',
    });
  });

  test('A copy id that does not fit gives a problem', () async {
    final id = await library.addThing(
      collection,
      {'name': 'A'},
      copyFields: {'condition': 'Mint'},
    );
    final copy = (await library.copiesOf(id)).single.id;
    final strange = await plan(
      await edited({'Copy id': newId(), 'Name': 'B', 'Condition': 'Poor'}),
    );
    expect(strange.problems.single.column, 'Copy id');
    expect(strange.newCopies, 0);
    await strange.apply();
    expect((await library.thing(id))!.title, 'B');
    expect((await library.copiesOf(id)).single.condition, 'Mint');

    final text = await exportCsv(library, collection);
    final twice = await plan(
      '$text${table(text).rows.single.map((c) => '"$c"').join(',')}\n',
    );
    expect(twice.problems.single.line, 3);
    expect(twice.problems.single.value, copy);
  });

  test('A changed value becomes a new value of the copy', () async {
    Future<List<(String, int, String)>> valuesOf(String copy) async => [
      for (final row in await store.db.select(store.db.copyValues).get())
        if (row.copyId == copy) (row.date, row.minor, row.currency),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    final id = await library.addThing(
      collection,
      {'name': 'A'},
      copyFields: {'paid': const Money(500, 'EUR').toJson()},
    );
    final copy = (await library.copiesOf(id)).single.id;
    final today = TestWall().now.toLocal().toIso8601String().substring(0, 10);
    await library.addValue(copy, const Money(1000, 'USD'), date: '2026-02-01');
    // A cell with no currency keeps the currency of the old value.
    await (await plan(await edited({'Value': '99.00'}))).apply();
    expect(await valuesOf(copy), [
      ('2026-02-01', 1000, 'USD'),
      (today, 9900, 'USD'),
    ]);
    expect((await plan(await exportCsv(library, collection))).isEmpty, isTrue);

    // A day has one value, so the last import of the day wins.
    await (await plan(await edited({'Value': '98.00 USD'}))).apply();
    expect((await valuesOf(copy)).last, (today, 9800, 'USD'));
    expect(await valuesOf(copy), hasLength(2));

    // A new row for one more copy keeps its value and its number of copies.
    final more = await plan(
      '${await edited({'Copy id': '', 'Value': '7.00 EUR'})}\n',
    );
    await more.apply();
    final added = (await library.copiesOf(id)).where((c) => c.id != copy);
    expect((await valuesOf(added.single.id)).single.$2, 700);
  });

  test('A bad number of copies adds no copy to an item', () async {
    final id = await library.addThing(collection, {'name': 'A'});
    final result = await plan(
      'Thing id,Copy id,Name,Quantity\n$id,,A,many\n',
      options: const CsvOptions(currency: 'EUR', leaveOutBadValues: true),
    );
    expect(result.problems.single.column, 'Quantity');
    expect(result.newCopies, 0);
  });

  test('A number of copies does not change the copies of an item', () async {
    final id = await library.addThing(collection, {'name': 'A'});
    final copy = (await library.copiesOf(id)).single.id;
    final result = await plan(
      'Thing id,Copy id,Name,Number of copies\n'
      '$id,$copy,A,3\n'
      '$id,$copy,A,1\n'
      '$id,,A,2\n',
      map: const CsvMap(
        id: 'x',
        name: 'X',
        typeId: cardTypeId,
        needs: [],
        columns: [
          CsvColumn('Thing id', '_thing'),
          CsvColumn('Copy id', '_copy'),
          CsvColumn('Name', 'name'),
          CsvColumn('Number of copies', '_quantity'),
        ],
      ),
    );
    final problem = result.problems.first;
    expect((problem.line, problem.column), (2, 'Number of copies'));
    expect(result.newCopies, 2);
  });

  test('A tag with a comma, a quotation mark, or a long name stays', () async {
    final id = await library.addThing(collection, {'name': 'A'});
    final names = ['Smith, John', 'a; b', 'the "best", 1', '"q"', 'L' * 300];
    for (final name in [...names, 'Plain']) {
      await library.setTag([id], await library.tag(name), true);
    }
    final text = await exportCsv(library, collection);
    final again = await plan(text);
    expect(again.problems, isEmpty);
    expect(again.isEmpty, isTrue);

    // A different library gets the same tags.
    final second = await openStore();
    addTearDown(second.close);
    final other = Library(second);
    final there = await other.addCollection(cardType(), 'Cards');
    final file = table(text);
    await (await CsvPlan.make(
      other,
      there,
      file,
      CsvMap.guess(cardType(), file.headers),
      euro,
    )).apply();
    final made = await second.db.select(second.db.tags).get();
    expect(made.map((t) => t.name).toSet(), {...names, 'Plain'});
  });

  test('The tags of a different app keep their rule', () async {
    final id = await library.addThing(collection, {'name': 'Old'});
    await library.setTag([id], await library.tag('Smith, John'), true);
    await (await plan(
      'Name,Tags\nA,"x; y,z"\nB,"Smith, John"\nC,"12"" disc, x"\n',
    )).apply();
    final tags = await store.db.select(store.db.tags).get();
    expect(tags.map((t) => t.name).toSet(), {
      'Smith, John', 'x', 'y', 'z', '12" disc', //
    });
    final long = await plan('Name,Tags\nD,${'x' * 1001}\n');
    expect(long.problems.single.column, 'Tags');
  });

  test('A tag comes back after the user erased it', () async {
    await store.purge([await library.tag('Best')]);
    await (await plan('Name,Tags\nA,Best\n')).apply();
    final tags = await store.db.select(store.db.tags).get();
    expect([for (final tag in tags) (tag.name, tag.alive)], [('Best', true)]);
  });

  test('A very long cell of tags is a problem of its row', () async {
    final result = await plan('Name,Tags\nA,"""${'a' * 3000000}"\nB,x\n');
    expect(result.problems.single.line, 2);
    expect(result.count(CsvAction.add), 1);
  });

  test('A place with a slash in its name stays', () async {
    final shelf = await library.addLocation('Shelf A / B');
    final box = await library.addLocation('Box', parent: shelf);
    final id = await library.addThing(
      collection,
      {'name': 'A'},
      copyFields: {'location': box},
    );
    expect((await plan(await exportCsv(library, collection))).isEmpty, isTrue);

    // A new place goes into the place that is there.
    await (await plan(await edited({'Location': 'shelf a / b / Drawer / 1'})))
        .apply();
    final all = {
      for (final row in await store.db.select(store.db.locations).get())
        row.id: row,
    };
    expect(all, hasLength(4));
    final at = (await library.copiesOf(id)).single.locationId;
    expect(Library.pathOf(at, all), ['Shelf A / B', 'Drawer', '1']);
  });

  test('Of two places with one text, the copy keeps its own', () async {
    final whole = await library.addLocation('A / B');
    final a = await library.addLocation('A');
    final b = await library.addLocation('B', parent: a);
    for (final place in [whole, b]) {
      await library.addThing(
        collection,
        {'name': place},
        copyFields: {'location': place},
      );
    }
    expect((await plan(await exportCsv(library, collection))).isEmpty, isTrue);
  });

  /// A type with a calculated fact of a copy.
  TypeDef gradedType() => TypeDef.fromJson(
    typeJson()
      ..['id'] = '33333333-3333-4333-8333-333333333333'
      ..['copyFields'] = [
        {'key': 'grade', 'label': 'Grade', 'kind': 'number'},
        {
          'key': 'score',
          'label': 'Score',
          'kind': 'calculated',
          'formula': 'grade * 2 + double',
        },
      ],
  );

  test('An export has the calculated facts of a copy', () async {
    final graded = await library.addCollection(gradedType(), 'Graded');
    await library.addThing(
      graded,
      {'name': 'A', 'power': 5},
      copyFields: {'v:grade': 4},
    );
    await library.addThing(graded, {'name': 'B', 'power': 5}, copies: 0);
    final file = table(await exportCsv(library, graded));
    final at = file.headers.indexOf('Score');
    expect(file.rows.map((row) => row[at]), ['18', '']);
    final again = await CsvPlan.make(
      library,
      graded,
      file,
      CsvMap.guess(gradedType(), file.headers),
      euro,
    );
    expect(again.isEmpty, isTrue);
  });
}
