import 'dart:convert';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

Matcher refuses([String? path]) => throwsA(
  isA<InvalidFileException>().having(
    (e) => e.path,
    'path',
    path == null ? anything : contains(path),
  ),
);

Map<String, Object?> field(Map<String, Object?> json, int index) =>
    (json['thingFields']! as List<Object?>)[index]! as Map<String, Object?>;

Map<String, Object?> lookup() => {
  'source': 'Example',
  'site': 'https://example.com',
  'credit': 'Data from Example',
  'hosts': ['api.example.com'],
  'search': {
    'url': 'https://api.example.com/cards?q={query}',
    'items': 'data',
    'fields': {'name': 'name'},
  },
};

void main() {
  test('a valid type goes out and comes back the same', () {
    final type = cardType();
    expect(
      jsonEncode(TypeDef.parse(type.toFileText()).toJson()),
      jsonEncode(type.toJson()),
    );
    final withLookup = TypeDef.fromJson(typeJson()..['lookup'] = lookup());
    expect(
      jsonEncode(TypeDef.parse(withLookup.toFileText()).toJson()),
      jsonEncode(withLookup.toJson()),
    );
  });

  group('a broken type names the problem:', () {
    final cases = <String, (void Function(Map<String, Object?>), String)>{
      'no name': ((j) => j.remove('name'), 'name'),
      'empty name': ((j) => j['name'] = '  ', 'name'),
      'a bad id': ((j) => j['id'] = '../../etc', 'id'),
      'a newer format': ((j) => j['formatVersion'] = 99, 'formatVersion'),
      'an unknown entry': ((j) => j['script'] = 'x', 'script'),
      'no fields': ((j) => j['thingFields'] = <Object?>[], 'thingFields'),
      'an unknown kind': ((j) => field(j, 0)['kind'] = 'code', 'kind'),
      'a bad key': ((j) => field(j, 0)['key'] = "a') --", 'key'),
      'a double key': ((j) => field(j, 1)['key'] = 'name', 'thingFields[1]'),
      'a choice with no options': (
        (j) => field(j, 3).remove('options'),
        'options',
      ),
      'a wrong range': ((j) => field(j, 5)['min'] = 5000, 'min'),
      'a formula with an unknown field': (
        (j) => field(j, 6)['formula'] = 'nothing * 2',
        'formula',
      ),
      'a formula in a circle': (
        (j) => field(j, 6)['formula'] = 'double + 1',
        'formula',
      ),
      'a card with an unknown field': (
        (j) => (j['card']! as Map<String, Object?>)['title'] = 'nothing',
        'card.title',
      ),
      'an identity with a copy field': (
        (j) => j['identity'] = ['grade'],
        'identity',
      ),
    };
    for (final MapEntry(:key, value: (change, path)) in cases.entries) {
      test(key, () {
        final json = typeJson();
        change(json);
        expect(() => TypeDef.fromJson(json), refuses(path));
      });
    }
  });

  group('a hostile lookup is refused:', () {
    void Function(Map<String, Object?>) search(String url) =>
        (j) => (j['search']! as Map<String, Object?>)['url'] = url;
    final cases = <String, void Function(Map<String, Object?>)>{
      'no encryption': search('http://api.example.com/{query}'),
      'a host that is not in the list': search('https://evil.example.org/x'),
      'a host from a value': search('https://{query}.example.com/'),
      'a user name in the address': search('https://a@api.example.com/'),
      'a port': search('https://api.example.com:8443/'),
      'an unknown slot': search('https://api.example.com/{key}'),
      'an IP address': (j) => j['hosts'] = ['192.168.1.1'],
      'a local name': (j) => j['hosts'] = ['router.local'],
      'localhost': (j) => j['hosts'] = ['localhost'],
      'too many hosts': (j) =>
          j['hosts'] = [for (var i = 0; i < 9; i++) 'a$i.example.com'],
      'a field that does not exist': (j) =>
          (j['search']! as Map<String, Object?>)['fields'] = {'nope': 'x'},
      'a key for a different host': (j) => j['key'] = {
        'host': 'evil.example.org',
        'in': 'header',
        'name': 'X-Key',
        'guide': 'https://example.com/key',
      },
      'a key in a header of the app': (j) => j['key'] = {
        'host': 'api.example.com',
        'in': 'header',
        'name': 'Host',
        'guide': 'https://example.com/key',
      },
      'a body in a GET request': (j) =>
          (j['search']! as Map<String, Object?>)['body'] = {'a': 'b'},
    };
    for (final MapEntry(:key, value: change) in cases.entries) {
      test(key, () {
        final source = lookup();
        change(source);
        expect(
          () => TypeDef.fromJson(typeJson()..['lookup'] = source),
          refuses('lookup'),
        );
      });
    }
  });

  test('a file that is too large or too deep is refused', () {
    expect(() => TypeDef.parse('"${'x' * maxTypeBytes}"'), refuses());
    expect(() => TypeDef.parse('${'[' * 5000}${']' * 5000}'), refuses());
    expect(() => TypeDef.parse('{"a": '), refuses());
    expect(() => TypeDef.parse('[]'), refuses());
  });

  test('too many fields are refused', () {
    final json = typeJson();
    json['thingFields'] = [
      for (var i = 0; i < 61; i++) {'key': 'f$i', 'label': 'F', 'kind': 'text'},
    ];
    expect(() => TypeDef.fromJson(json), refuses('thingFields'));
  });

  test('each field kind accepts its values and refuses others', () {
    FieldDef make(FieldKind kind) => FieldDef(
      key: 'k',
      label: 'K',
      kind: kind,
      options: const ['Red', 'Blue'],
      min: kind == FieldKind.number ? 1 : null,
      max: kind == FieldKind.number ? 10 : null,
    );
    final cases = <FieldKind, (List<Object>, List<Object>)>{
      FieldKind.text: (['a'], [1, true]),
      FieldKind.number: ([1, 2.5], ['1', 0, 11]),
      FieldKind.yesNo: ([true, false], ['yes', 1]),
      FieldKind.date: (
        ['1999', '1999-02', '2024-02-29'],
        ['99', '1999-13', '2023-02-29', '1999-1-1'],
      ),
      FieldKind.choice: (['Red'], ['red', 'Green']),
      FieldKind.multiChoice: (
        [
          ['Red', 'Blue'],
        ],
        [
          ['Green'],
          'Red',
        ],
      ),
      FieldKind.link: (
        ['https://example.com/a'],
        ['javascript:alert(1)', 'file:///etc/passwd', 'example.com'],
      ),
      FieldKind.rating: ([1, 5], [0, 6, 2.5]),
    };
    for (final MapEntry(key: kind, value: (good, bad)) in cases.entries) {
      for (final value in good) {
        expect(make(kind).problemWith(value), null, reason: '$kind $value');
      }
      for (final value in bad) {
        expect(
          make(kind).problemWith(value),
          isNotNull,
          reason: '$kind $value',
        );
      }
    }
  });

  test('values convert, or say that they cannot', () {
    const number = FieldDef(
      key: 'n',
      label: 'N',
      kind: FieldKind.number,
      unit: 'g',
    );
    expect(number.convert('12.5'), 12.5);
    expect(number.convert('12,5'), 12.5);
    expect(number.convert('12 g'), 12);
    expect(number.convert('heavy'), null);
    const choice = FieldDef(
      key: 'c',
      label: 'C',
      kind: FieldKind.choice,
      options: ['Édition'],
    );
    expect(choice.convert(' edition '), 'Édition');
    const date = FieldDef(key: 'd', label: 'D', kind: FieldKind.date);
    expect(date.convert('2020/3/7'), '2020-03-07');
    const text = FieldDef(key: 't', label: 'T', kind: FieldKind.text);
    expect(text.convert(3.0), '3');
  });

  group('identity', () {
    final type = cardType();
    String? of(Map<String, Object?> values) => type.identityOf(values);
    const card = {
      'name': 'Éevee',
      'set_name': 'Base  Set',
      'number': '4',
      'variant': 'Holo',
      'language': 'en',
    };

    test('ignores case, spaces, and accents', () {
      expect(of({...card, 'set_name': 'base set'}), of(card));
    });
    test('sees a different variant and language', () {
      expect(of({...card, 'variant': 'Normal'}), isNot(of(card)));
      expect(of({...card, 'language': 'de'}), isNot(of(card)));
    });
    test('needs a value', () => expect(of({'name': 'x'}), null));
    test('uses the title if a field is empty', () {
      final a = of({'name': 'A', 'set_name': 'Base'});
      expect(a, isNot(of({'name': 'B', 'set_name': 'Base'})));
      expect(a, of({'name': 'a', 'set_name': 'Base'}));
    });
    test('gives nothing for a type with no identity fields', () {
      final rocks = type.copyWith(identity: []);
      expect(rocks.identityOf(card), null);
    });
  });

  test('a circle after a merge gives no value and does not stop the app', () {
    const calculated = FieldKind.calculated;
    final type = cardType().copyWith(
      thingFields: const [
        FieldDef(key: 'name', label: 'N', kind: FieldKind.text),
        FieldDef(key: 'a', label: 'A', kind: calculated, formula: 'b + 1'),
        FieldDef(key: 'b', label: 'B', kind: calculated, formula: 'a + 1'),
      ],
    );
    expect(type.calculate({'name': 'x'})['a'], null);
  });

  /// A type with [count] calculated fields after the field `power`.
  TypeDef chain(int count, String Function(String before) formula) {
    final json = typeJson();
    (json['thingFields']! as List<Object?>).addAll([
      for (var i = 0; i < count; i++)
        {
          'key': 'f$i',
          'label': 'F$i',
          'kind': 'calculated',
          'formula': formula(i == 0 ? 'power' : 'f${i - 1}'),
        },
    ]);
    return TypeDef.fromJson(json);
  }

  test('The longest chain of formulas calculates each field one time', () {
    final type = chain(53, (before) => '$before + $before');
    final watch = Stopwatch()..start();
    expect(type.calculate({'power': 1})['f52'], 1 << 53);
    expect(watch.elapsedMilliseconds, lessThan(1000));
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('A chain of long formulas has a result', () {
    final type = chain(53, (before) => '$before${' +1' * 160}');
    expect(type.calculate({'power': 1})['f52'], 1 + 53 * 160);
  });

  test('The order of the fields does not change a result', () {
    const fields = [
      FieldDef(key: 'n', label: 'N', kind: FieldKind.number),
      // These two are a circle, and the third one only reads it.
      FieldDef(
        key: 'a',
        label: 'A',
        kind: FieldKind.calculated,
        formula: 'b & "x"',
      ),
      FieldDef(
        key: 'b',
        label: 'B',
        kind: FieldKind.calculated,
        formula: 'a & "y"',
      ),
      FieldDef(
        key: 'c',
        label: 'C',
        kind: FieldKind.calculated,
        formula: 'a & "z"',
      ),
      FieldDef(
        key: 'd',
        label: 'D',
        kind: FieldKind.calculated,
        formula: 'e + 1',
      ),
      FieldDef(
        key: 'e',
        label: 'E',
        kind: FieldKind.calculated,
        formula: 'n * 2',
      ),
    ];
    for (final order in [fields, fields.reversed.toList()]) {
      final type = cardType().copyWith(thingFields: order);
      expect(type.calculate({'n': 2}), {
        'n': 2,
        'a': null,
        'b': null,
        'c': 'z',
        'd': 5,
        'e': 4,
      });
    }
  });

  test('A formula of a copy reads the item and its formulas', () {
    final type = cardType().copyWith(
      copyFields: const [
        FieldDef(key: 'grade', label: 'G', kind: FieldKind.number),
        FieldDef(
          key: 'sum',
          label: 'S',
          kind: FieldKind.calculated,
          formula: 'double + grade',
        ),
      ],
    );
    expect(
      type.calculate({'grade': 1}, thingValues: {'power': 4}, forCopy: true),
      {'grade': 1, 'sum': 9},
    );
  });

  test('A number that is not finite does not fit, and it gives no error', () {
    for (final kind in [FieldKind.number, FieldKind.rating]) {
      final field = FieldDef(key: 'k', label: 'K', kind: kind);
      for (final text in ['NaN', 'Infinity', '-Infinity', '1e999', '0x10']) {
        expect(field.convert(text), isNull, reason: '$kind $text');
      }
      expect(field.convert('3'), 3);
    }
  });

  group('checklist', () {
    Map<String, Object?> json() => {
      'checklistVersion': 1,
      'id': newId(),
      'version': 1,
      'name': 'Series one',
      'author': 'Someone',
      'typeId': cardTypeId,
      'entries': <Object?>[
        <String, Object?>{'id': newId(), 'label': 'First', 'number': '1'},
        {
          'id': newId(),
          'label': 'Second',
          'variant': 'Holo',
          'values': {'power': 5},
        },
      ],
    };

    test('goes out and comes back the same', () {
      final list = Checklist.fromJson(json());
      expect(
        jsonEncode(Checklist.parse(list.toFileText()).toJson()),
        jsonEncode(list.toJson()),
      );
    });

    test('a hostile file is refused', () {
      Map<String, Object?> entry(Map<String, Object?> j) =>
          (j['entries']! as List<Object?>)[0]! as Map<String, Object?>;
      final changes = <void Function(Map<String, Object?>)>[
        (j) => j['entries'] = <Object?>[],
        (j) => entry(j)['owned'] = true,
        (j) => entry(j)['id'] = 'x',
        (j) => entry(j)['label'] = 'x' * 301,
        (j) => entry(j)['values'] = {"a' OR 1": 1},
        (j) => entry(j)['values'] = {
          'a': {'deep': 1},
        },
        (j) => (j['entries']! as List<Object?>).add(entry(j)),
        (j) => j['copies'] = <Object?>[],
        (j) => j['typeId'] = 'x',
        (j) => j['entries'] = [
          for (var i = 0; i <= maxChecklistEntries; i++) const <String, int>{},
        ],
      ];
      for (final (i, change) in changes.indexed) {
        final each = json();
        change(each);
        expect(() => Checklist.fromJson(each), refuses(), reason: 'case $i');
      }
    });

    test('a newer version tells what changes', () {
      final old = Checklist.fromJson(json());
      final next = Checklist(
        id: old.id,
        version: 2,
        name: old.name,
        typeId: old.typeId,
        entries: [
          ChecklistEntry(id: old.entries[0].id, label: 'New name'),
          ChecklistEntry(id: newId(), label: 'Third'),
        ],
      );
      final changes = ChecklistChanges(old.entries, next);
      expect(changes.added.single.label, 'Third');
      expect(changes.changed.single.label, 'New name');
      expect(changes.removed.single.label, 'Second');
    });
  });

  test('A date field reads the dates of other programs', () {
    const field = FieldDef(key: 'd', label: 'D', kind: FieldKind.date);
    expect(field.convert('September 12, 2013'), '2013-09-12');
    expect(field.convert('12th Sep 2013'), '2013-09-12');
    expect(field.convert('Sept 2013'), '2013-09');
    expect(field.convert('2020/1/5'), '2020-01-05');
    expect(field.convert('2020-01-05 10:40:35'), '2020-01-05');
    expect(field.convert('Smarch 2013'), isNull);
    expect(field.convert('February 30, 2013'), isNull);
  });

  test('An option with a comma stays one option', () {
    const field = FieldDef(
      key: 'state',
      label: 'State',
      kind: FieldKind.multiChoice,
      options: ['Open', 'Open, displayed', 'Boxed', 'A; b, c'],
    );
    expect(field.convert('Open, displayed; Boxed'), [
      'Open, displayed',
      'Boxed',
    ]);
    expect(field.convert('Boxed, open'), ['Boxed', 'Open']);
    expect(field.convert('a; b, c;Open'), ['A; b, c', 'Open']);
    expect(field.convert('Open, sold'), isNull);
  });

  test('a file of a type leaves out the hidden fields that nothing uses', () {
    final type = manyHiddenFields();
    final file = TypeDef.parse(type.toFileText());
    expect(file.thingFields.where((f) => f.hidden).map((f) => f.key), [
      'old_a',
      'old_b',
      'used',
    ]);
    expect(file.visibleThingFields, hasLength(8));
    expect(file.copyFields.map((f) => f.key), ['grade']);
    // The library keeps all fields, with their values.
    expect(type.toJson()['thingFields'], hasLength(81));
  });

  test('a file of a type keeps a hidden field that a source fills', () {
    final json = typeJson();
    field(json, 5)['hidden'] = true;
    json['thingFields'] = (json['thingFields']! as List<Object?>)..removeLast();
    final source = lookup();
    (source['search']! as Map<String, Object?>)['fields'] = {
      'name': 'name',
      'power': 'power',
    };
    json['lookup'] = source;
    final type = TypeDef.fromJson(json);
    final file = TypeDef.parse(type.toFileText());
    expect(jsonEncode(file.toJson()), jsonEncode(type.toJson()));
  });
}
