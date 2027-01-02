import 'dart:convert';
import 'dart:io';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

Iterable<File> filesOf(String folder) =>
    Directory('../../app/assets/$folder')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.json'));

void main() {
  final types = {
    for (final file in filesOf('types'))
      file.uri.pathSegments.last: TypeDef.parse(file.readAsStringSync()),
  };
  final maps = {
    for (final file in filesOf('maps'))
      file.uri.pathSegments.last: CsvMap.fromJson(
        jsonDecode(file.readAsStringSync()),
      ),
  };
  final byId = {for (final type in types.values) type.id: type};

  test('Each built-in type is correct, and has its own id and name', () {
    expect(types, isNotEmpty);
    expect(byId, hasLength(types.length));
    expect(
      types.values.map((type) => type.name).toSet(),
      hasLength(types.length),
    );
  });

  for (final MapEntry(key: name, value: type) in types.entries) {
    test('$name keeps its content in a file and in a library', () async {
      final again = TypeDef.fromJson(jsonDecode(jsonEncode(type.toJson())));
      expect(jsonEncode(again.toJson()), jsonEncode(type.toJson()));
      final store = await openStore();
      addTearDown(store.close);
      final library = Library(store);
      final collection = await library.addCollection(type, 'Test');
      final id = await library.addThing(collection, {type.title: 'First'});
      expect((await library.thing(id))!.title, 'First');
    });
  }

  test('Each map has a type and gives values to fields that exist', () {
    expect(maps, isNotEmpty);
    for (final MapEntry(key: name, value: map) in maps.entries) {
      final type = byId[map.typeId];
      expect(type, isNotNull, reason: name);
      final known = {
        for (final field in [...type!.thingFields, ...type.copyFields])
          field.key: field,
      };
      for (final column in map.columns) {
        if (CsvPart.of(column.target) != null) continue;
        final field = known[column.target];
        expect(field, isNotNull, reason: '$name: ${column.target}');
        if (field!.kind != FieldKind.choice) continue;
        for (final value in column.replace.values) {
          if (value.isEmpty) continue;
          expect(field.convert(value), isNotNull, reason: '$name: $value');
          expect(field.options, contains(value), reason: name);
        }
      }
    }
  });

  /// The first line has the columns that the app writes. The rows are invented.
  Future<(CsvPlan, List<ThingSummary>, Library)> import(
    String map,
    String text,
  ) async {
    final file = CsvTable.read(utf8.encode(text));
    expect(
      maps.entries.where((e) => e.value.fits(file.headers)).map((e) => e.key),
      [map],
      reason: 'Only one map fits this file',
    );
    final store = await openStore();
    addTearDown(store.close);
    final library = Library(store);
    final use = maps[map]!;
    final id = await library.addCollection(byId[use.typeId]!, 'Test');
    final plan = await CsvPlan.make(
      library,
      id,
      file,
      use,
      const CsvOptions(currency: 'EUR'),
    );
    expect(plan.problems.map((p) => '${p.column}: ${p.reason}'), isEmpty);
    await plan.apply();
    final things = await store.db
        .queryThings(ThingQuery(collectionId: id))
        .get();
    return (plan, things, library);
  }

  test('A file of Goodreads', () async {
    final (_, things, library) = await import('goodreads.json', '''
Book Id,Title,Author,Author l-f,Additional Authors,ISBN,ISBN13,My Rating,Average Rating,Publisher,Binding,Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Bookshelves with positions,Exclusive Shelf,My Review,Spoiler,Private Notes,Read Count,Owned Copies
1,A Book,Ann Example,"Example, Ann",,"=""0000000000""","=""9780000000002""",4,3.9,Press,Kindle Edition,120,2001,1999,,2020/01/02,,,read,,,,1,0
2,B Book,Ann Example,"Example, Ann",,"=""""","=""""",0,3.9,Press,Paperback,120,2001,1999,,2020/01/02,to-read,to-read (#1),to-read,,,,0,0
''');
    expect(things.map((t) => (t.title, t.copies, t.wanted)), [
      ('A Book', 1, false),
      ('B Book', 0, true),
    ]);
    final first = (await library.thing(things.first.id))!;
    final values = jsonDecode(first.fieldValues) as Map<String, Object?>;
    expect(values['isbn'], '9780000000002');
    expect(values['binding'], 'E-book');
    expect(values['rating'], 4);
    expect(values['read'], true);
  });

  test('A file of Discogs', () async {
    final (_, things, library) = await import('discogs.json', '''
Catalog#,Artist,Title,Label,Format,Rating,Released,release_id,CollectionFolder,Date Added,Collection Media Condition,Collection Sleeve Condition,Collection Notes
AB 1,The Tests,Loud,Label,"LP, Album",,0,1,Uncategorized,2020-01-02 10:40:35,Very Good Plus (VG+),No Cover,
''');
    final copy = (await library.copiesOf(things.single.id)).single;
    expect(copy.condition, 'Very Good Plus');
    expect(copy.acquired, '2020-01-02');
    expect(jsonEncode(copy.fieldValues), contains('No sleeve'));
  });

  test('A file of BoardGameGeek has ratings from 1 to 10', () async {
    final (_, things, library) = await import('boardgamegeek.json', '''
objectname,objectid,rating,numplays,weight,own,fortrade,want,wanttobuy,wanttoplay,prevowned,preordered,wishlist,wishlistpriority,wishlistcomment,comment,conditiontext,haspartslist,wantpartslist,collid,baverage,average,avgweight,rank,numowned,objecttype,originalname,minplayers,maxplayers,playingtime,maxplaytime,minplaytime,yearpublished,bggrecplayers,bggbestplayers,bggrecagerange,bgglanguagedependence,publisherid,imageid,year,language,other,itemtype,barcode,pricepaid,pp_currency,currvalue,cv_currency,acquisitiondate,acquiredfrom,quantity,privatecomment,invlocation,invdate,version_publishers,version_languages,version_yearpublished,version_nickname
Farm,1,8,3,0,1,0,0,0,0,0,0,0,3,,,,,,9,7,7,2.5,1,1,thing,,2,4,60,60,60,1999,,,,,,,,,,standalone,,20.00,USD,0.00,,,,,,Shelf,,Press,,,
Moon,2,0,0,0,0,0,0,0,0,0,0,1,3,,,,,,8,7,7,2.5,1,1,thing,,2,4,60,60,60,1999,,,,,,,,,,standalone,,0.00,USD,0.00,,,,,,,,,,,
''');
    expect(things.map((t) => (t.title, t.copies, t.wanted)), [
      ('Farm', 1, false),
      ('Moon', 0, true),
    ]);
    final farm = (await library.thing(things.first.id))!;
    expect(jsonEncode(farm.toJson()), contains(r'rating\":4'));
    final copy = (await library.copiesOf(farm.id)).single;
    expect((copy.paidMinor, copy.paidCurrency), (2000, 'USD'));
  });

  const cards = {
    'manabox.json': '''
Name,Set code,Set name,Collector number,Foil,Rarity,Quantity,ManaBox ID,Scryfall ID,Purchase price,Misprint,Altered,Condition,Language,Purchase price currency
Test Bolt,TST,Test Set,7,foil,common,2,1,x,1.50,false,false,light_played,zh_TW,EUR
''',
    'moxfield.json': '''
"Count","Tradelist Count","Name","Edition","Condition","Language","Foil","Tags","Last Modified","Collector Number","Alter","Proxy","Purchase Price"
"2","0","Test Bolt","tst","Good (Lightly Played)","Chinese Traditional","foil","","2024-01-01","7","False","False","1.50"
''',
    'dragon-shield.json': '''
Folder Name,Quantity,Trade Quantity,Card Name,Set Code,Set Name,Card Number,Condition,Printing,Language,Price Bought,Date Bought,LOW,MID,MARKET
Box,2,0,Test Bolt,TST,Test Set,7,LightPlayed,Foil,Traditional Chinese,1.50,2024-01-01,0.1,0.2,0.3
''',
    'deckbox.json': '''
Count,Tradelist Count,Name,Edition,Edition Code,Card Number,Condition,Language,Foil,Signed,Artist Proof,Altered Art,Misprint,Promo,Textless,Printing Id,Printing Note,Tags,My Price
2,0,Test Bolt,Test Set,tst,7,Good (Lightly Played),Traditional Chinese,foil,,,,,,,1,,,\$0
''',
  };
  for (final MapEntry(key: map, value: text) in cards.entries) {
    test('$map gives the card, the finish, and the condition', () async {
      final (plan, things, library) = await import(map, text);
      expect(plan.newCopies, 2);
      final thing = (await library.thing(things.single.id))!;
      final values = jsonEncode(thing.toJson());
      expect(values, contains(r'finish\":\"Foil'));
      expect(values, contains(r'language\":\"Traditional Chinese'));
      expect(values, contains(r'number\":\"7'));
      final copies = await library.copiesOf(thing.id);
      expect(copies.map((c) => c.condition), [
        'Lightly Played',
        'Lightly Played',
      ]);
    });
  }

  for (final (map, header, row) in const [
    (
      'moxfield.json',
      'Count,Tradelist Count,Name,Edition,Collector Number,Foil,Language,'
          'Last Modified,Proxy',
      '1,0,Test Bolt,tst,7,,English,2026-01-01,False',
    ),
    (
      'deckbox.json',
      'Count,Tradelist Count,Name,Edition,Edition Code,Card Number,Foil,'
          'Language',
      '1,0,Test Bolt,Test Set,tst,7,,English',
    ),
  ]) {
    test('A normal card of $map is the normal card that is there', () async {
      final use = maps[map]!;
      final store = await openStore();
      addTearDown(store.close);
      final library = Library(store);
      final collection = await library.addCollection(byId[use.typeId]!, 'Test');
      await library.addThing(collection, {
        'name': 'Test Bolt',
        'set_name': 'Test Set',
        'set_code': 'tst',
        'number': '7',
        'finish': 'Normal',
        'language': 'English',
      });
      final result = await CsvPlan.make(
        library,
        collection,
        CsvTable.read(utf8.encode('$header\n$row\n')),
        use,
        const CsvOptions(currency: 'USD'),
      );
      expect(result.problems, isEmpty);
      expect(result.rows.single.action, CsvAction.skip);
    });
  }

  test('The user can choose each place that a map uses', () {
    for (final MapEntry(key: name, value: map) in maps.entries) {
      final places = [
        for (final (_, target) in csvTargets(byId[map.typeId]!)) target,
      ];
      expect(places.toSet(), hasLength(places.length));
      expect(
        places,
        containsAll(map.columns.map((c) => c.target).toSet()),
        reason: name,
      );
    }
  });

  const games =
      'objectname,objectid,collid,own,yearpublished,pricepaid,pp_currency,'
      'currvalue,cv_currency';

  test('A value of BoardGameGeek has its own currency', () async {
    final (_, things, library) = await import(
      'boardgamegeek.json',
      '$games\nA,1,1,1,1999,20.00,USD,30.00,EUR\n'
          'B,2,2,1,1999,20.00,USD,30.00,\n',
    );
    final values = {
      for (final row in await library.db.select(library.db.copyValues).get())
        row.copyId: row.currency,
    };
    final currencies = [
      for (final thing in things)
        for (final copy in await library.copiesOf(thing.id))
          (copy.paidCurrency, values[copy.id]),
    ];
    expect(currencies, [('USD', 'EUR'), ('USD', 'USD')]);
  });

  test('A very old game of BoardGameGeek goes in', () async {
    final (_, things, library) = await import(
      'boardgamegeek.json',
      '$games\nA,1,1,1,-2200,,,,\nB,2,2,1,700,,,,\nC,3,3,1,0,,,,\n'
          'D,4,4,1,1999,,,,\n',
    );
    expect(
      [
        for (final thing in things)
          (jsonDecode((await library.thing(thing.id))!.fieldValues)
              as Map<String, Object?>)['year'],
      ],
      [null, '0700', null, '1999'],
    );
  });
}
