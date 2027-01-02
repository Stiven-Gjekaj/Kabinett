import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Gives saved answers and keeps each request.
class SavedTransport implements LookupTransport {
  SavedTransport(this.answers);

  final Map<String, Object?> answers;
  final requests = <LookupRequest>[];

  @override
  Future<LookupResponse> send(LookupRequest request, {int maxBytes = 0}) async {
    requests.add(request);
    final answer = answers['${request.uri}'];
    if (answer is LookupResponse) return answer;
    if (answer == null) return LookupResponse(404, Uint8List(0));
    return LookupResponse(200, utf8.encode(jsonEncode(answer)));
  }
}

TypeDef typeWith(Map<String, Object?> lookup) => TypeDef.fromJson({
  ...typeJson(),
  'lookup': {
    'source': 'Test source',
    'site': 'https://example.com',
    'credit': 'Data from the test source',
    'hosts': ['api.example.com', 'img.example.com'],
    // The list of sets and the entries of a set need each other.
    if (lookup['sets'] == null && lookup['setEntries'] != null) 'sets': _plain,
    if (lookup['setEntries'] == null && lookup['sets'] != null)
      'setEntries': _plain,
    ...lookup,
  },
});

const _plain = {'url': 'https://api.example.com/x', 'id': 'id', 'name': 'name'};

LookupResponse status(int code, [Map<String, String> headers = const {}]) =>
    LookupResponse(code, Uint8List(0), headers: headers);

Matcher problem(LookupProblem kind) =>
    throwsA(isA<LookupException>().having((e) => e.problem, 'problem', kind));

void main() {
  final search = {
    'url': 'https://api.example.com/cards?q={query}',
    'items': 'data',
    'id': 'id',
    'name': 'name',
    'number': 'no',
    'image': {'path': 'img', 'suffix': '/low.jpg'},
    'fields': {
      'name': 'name',
      'set_name': 'set.name',
      'power': 'hp',
      'language': {'const': 'English'},
    },
  };

  test('A search reads the fields and leaves the wrong values out', () async {
    final type = typeWith({'search': search});
    final net = SavedTransport({
      'https://api.example.com/cards?q=a%20%26%20b': {
        'data': [
          {
            'id': 'x1',
            'name': 'First',
            'no': 4,
            'img': 'https://img.example.com/x1',
            'set': {'name': 'Base'},
            'hp': '60',
          },
          {
            'id': 'x2',
            'name': 'Second',
            'hp': 'much',
            'img': 'https://bad.org',
          },
          {'id': 'x3'},
        ],
      },
    });
    final found = await LookupClient(net).search(type, ' a & b ');
    expect(found, hasLength(2));
    expect(found.first.number, '4');
    expect(found.first.image, Uri.parse('https://img.example.com/x1/low.jpg'));
    expect(found.first.values, {
      'name': 'First',
      'set_name': 'Base',
      'power': 60,
      'language': 'English',
    });
    expect(found.last.values.containsKey('power'), isFalse);
    expect(found.last.image, isNull);
  });

  test('A result has no very long name, id, or number', () async {
    final type = typeWith({
      'search': {...search, 'variant': 'var'},
    });
    final long = 'x' * 100000;
    final found = await LookupClient(
      SavedTransport({
        'https://api.example.com/cards?q=x': {
          'data': [
            {'id': long, 'name': long, 'no': long, 'var': long},
            {'name': long},
          ],
        },
      }),
    ).search(type, 'x');
    expect(found, hasLength(2));
    for (final one in found) {
      expect(one.name, hasLength(300));
      expect(one.id, hasLength(300));
    }
    expect(found.first.number, hasLength(300));
    expect(found.first.variant, hasLength(300));
  });

  test('Each error of a source has its own kind', () async {
    final type = typeWith({'search': search});
    Future<void> check(Object? answer, LookupProblem kind) => expectLater(
      LookupClient(
        SavedTransport({'https://api.example.com/cards?q=x': answer}),
      ).search(type, 'x'),
      problem(kind),
    );
    await check({'data': <Object?>[]}, LookupProblem.notFound);
    await check(status(404), LookupProblem.notFound);
    await check(status(429), LookupProblem.busy);
    await check(status(503), LookupProblem.busy);
    await check(status(500), LookupProblem.badAnswer);
    await check(
      LookupResponse(200, utf8.encode('<html>')),
      LookupProblem.badAnswer,
    );
    await expectLater(
      LookupClient(SavedTransport({})).search(type, '  '),
      problem(LookupProblem.notFound),
    );
    await expectLater(
      LookupClient(SavedTransport({})).barcode(type, '1'),
      problem(LookupProblem.notFound),
    );
  });

  test('The key goes to its own host only', () async {
    final type = typeWith({
      'search': search,
      'key': {
        'host': 'api.example.com',
        'in': 'header',
        'name': 'X-Key',
        'guide': 'https://example.com/keys',
      },
    });
    final net = SavedTransport({
      'https://api.example.com/cards?q=x': status(302, {
        'location': 'https://img.example.com/moved',
      }),
      'https://img.example.com/moved': {
        'data': [
          {'id': '1', 'name': 'One'},
        ],
      },
    });
    final client = LookupClient(net, keyOf: (host) async => 'secret');
    expect(await client.search(type, 'x'), hasLength(1));
    expect(net.requests.first.headers, {'X-Key': 'secret'});
    expect(net.requests.last.headers, isEmpty);

    await expectLater(
      LookupClient(net).search(type, 'x'),
      problem(LookupProblem.needsKey),
    );
    await expectLater(
      LookupClient(
        SavedTransport({'https://api.example.com/cards?q=x': status(401)}),
        keyOf: (_) async => 'old',
      ).search(type, 'x'),
      problem(LookupProblem.keyRefused),
    );
  });

  test('A redirect to a host that is not in the list stops', () async {
    final type = typeWith({'search': search});
    for (final target in [
      'https://other.example.com/x',
      'http://api.example.com/x',
      'https://127.0.0.1/x',
      'https://api.example.com:8443/x',
      'https://user@api.example.com/x',
    ]) {
      final net = SavedTransport({
        'https://api.example.com/cards?q=x': status(301, {'location': target}),
      });
      await expectLater(
        LookupClient(net).search(type, 'x'),
        problem(LookupProblem.refused),
        reason: target,
      );
      expect(net.requests, hasLength(1));
    }
  });

  test('A redirect circle stops', () async {
    final type = typeWith({'search': search});
    const address = 'https://api.example.com/cards?q=x';
    final net = SavedTransport({
      address: status(302, {'location': address}),
    });
    await expectLater(
      LookupClient(net).search(type, 'x'),
      problem(LookupProblem.badAnswer),
    );
    expect(net.requests.length, lessThan(6));
  });

  test('The client keeps the time between two requests', () async {
    final type = typeWith({'search': search, 'minIntervalMs': 500});
    var now = DateTime.utc(2026);
    final waits = <Duration>[];
    final client = LookupClient(
      SavedTransport({
        'https://api.example.com/cards?q=x': {
          'data': [
            {'id': '1', 'name': 'One'},
          ],
        },
      }),
      now: () => now,
      wait: (time) async {
        waits.add(time);
        now = now.add(time);
      },
    );
    await client.search(type, 'x');
    await client.search(type, 'x');
    now = now.add(const Duration(seconds: 2));
    await client.search(type, 'x');
    expect(waits, [const Duration(milliseconds: 500)]);
  });

  test('A set with flags for the variants becomes a checklist', () async {
    final type = typeWith({
      'setEntries': {
        'method': 'POST',
        'url': 'https://api.example.com/graphql',
        'body': {'query': 'cards(set: "{setId}", page: {page})'},
        'items': 'data.cards',
        'id': 'id',
        'name': 'name',
        'number': 'localId',
        'variant': r'$flag',
        'variants': {
          'flags': {'variants.normal': 'Normal', 'variants.holo': 'Holo'},
        },
        'fields': {'name': 'name', 'number': 'localId', 'variant': r'$flag'},
      },
    });
    Map<String, Object?> card(String id, bool normal, bool holo) => {
      'id': 's-$id',
      'localId': id,
      'name': 'Card $id',
      'variants': {'normal': normal, 'holo': holo},
    };
    final pages = [
      [card('10', true, true), card('2', false, true)],
      [card('1', true, false)],
      <Object?>[],
    ];
    final bodies = <String>[];
    final net = _PageTransport((body) {
      bodies.add(body);
      return {
        'data': {'cards': pages[bodies.length - 1]},
      };
    });
    const set = LookupSet('b"1', 'Base', 3);
    final list = await LookupClient(net).checklist(type, set);
    expect(list.entries.map((e) => '${e.number} ${e.variant}'), [
      '1 Normal',
      '2 Holo',
      '10 Normal',
      '10 Holo',
    ]);
    expect(list.entries.first.values['variant'], 'Normal');
    // The set id has a quotation mark, and it cannot end the text.
    expect(jsonDecode(bodies.first), {'query': r'cards(set: "b\"1", page: 1)'});
    expect(bodies, hasLength(3));

    bodies.clear();
    final again = await LookupClient(net).checklist(type, set, version: 2);
    expect(again.id, list.id);
    expect(
      again.entries.map((e) => e.id).toList(),
      list.entries.map((e) => e.id).toList(),
    );
    expect(list.entries.map((e) => e.id).toSet(), hasLength(4));
    // The file of the checklist passes its own check.
    expect(Checklist.parse(list.toFileText()).entries, hasLength(4));
  });

  test('A list of variants gives the ones of this set only', () async {
    final type = typeWith({
      'setEntries': {
        'url': 'https://api.example.com/cards?set={setName}',
        'items': 'data',
        'id': r'$each.code',
        'name': 'name',
        'number': r'$each.code',
        'variant': r'$each.rarity',
        'variants': {
          'each': 'printings',
          'where': {'set': '{setName}'},
        },
        'fields': {'name': 'name', 'number': r'$each.code'},
      },
    });
    final net = SavedTransport({
      'https://api.example.com/cards?set=Set%20A': {
        'data': [
          {
            'name': 'Dragon',
            'printings': [
              {'set': 'Set A', 'code': 'A-1', 'rarity': 'Common'},
              {'set': 'Set B', 'code': 'B-1', 'rarity': 'Common'},
              {'set': 'Set A', 'code': 'A-1', 'rarity': 'Ultra'},
            ],
          },
        ],
      },
    });
    final list = await LookupClient(net)
        .checklist(type, const LookupSet('Set A', 'Set A', null));
    expect(list.entries.map((e) => e.variant), ['Common', 'Ultra']);
    expect(list.entries.map((e) => e.number).toSet(), {'A-1'});
  });

  test('The next address of a page must be in the list', () async {
    final type = typeWith({
      'sets': {
        'url': 'https://api.example.com/sets',
        'items': 'data',
        'next': 'next',
        'id': 'id',
        'name': 'name',
        'count': 'n',
      },
    });
    Map<String, Object?> page(String id, String? next) => {
      'data': [
        {'id': id, 'name': 'Set $id', 'n': 5},
      ],
      'next': next,
    };
    final sets = await LookupClient(
      SavedTransport({
        'https://api.example.com/sets': page('1', 'https://api.example.com/p2'),
        'https://api.example.com/p2': page('2', 'https://api.example.com/p2'),
      }),
    ).sets(type);
    // The second page names itself, and the client reads it only two times.
    expect(sets.map((s) => s.id).toSet(), {'1', '2'});
    expect(sets.first.count, 5);
    await expectLater(
      LookupClient(
        SavedTransport({
          'https://api.example.com/sets': page('1', 'https://evil.example.org'),
        }),
      ).sets(type),
      problem(LookupProblem.refused),
    );
  });

  test('A set with many pages is complete, or it is an error', () async {
    final type = typeWith({
      'sets': {
        'url': 'https://api.example.com/sets',
        'items': 'data',
        'next': 'next',
        'id': 'id',
        'name': 'name',
      },
    });
    Future<List<LookupSet>> read(int pages) => LookupClient(
      SavedTransport({
        for (var i = 1; i <= pages; i++)
          'https://api.example.com/sets${i == 1 ? '' : '/$i'}': {
            'data': [
              {'id': '$i', 'name': 'Set $i'},
            ],
            if (i < pages) 'next': 'https://api.example.com/sets/${i + 1}',
          },
      }),
      wait: (_) async {},
    ).sets(type);
    expect(await read(80), hasLength(80));
    expect(await read(200), hasLength(200));
    await expectLater(read(201), problem(LookupProblem.badAnswer));
  });

  test('A value rule replaces, joins, and shortens', () async {
    final type = typeWith({
      'search': {
        'url': 'https://api.example.com/{query}',
        'name': {
          'first': ['missing', 'title'],
        },
        'fields': {
          'name': {'path': 'people.*.name', 'join': ' and ', 'take': 2},
          'set_name': {'path': 'date', 'take': 4},
          'variant': {
            'path': 'foil',
            'replace': {'true': 'Holo', 'false': 'Normal'},
          },
          'language': {'path': 'tags.1'},
        },
      },
    });
    final found = await LookupClient(
      SavedTransport({
        'https://api.example.com/x': {
          'title': 'T',
          'date': '1999-01-09',
          'foil': true,
          'tags': ['a', 'b'],
          'people': [
            {'name': 'A'},
            {'name': 'B'},
            {'name': 'C'},
          ],
        },
      }),
    ).search(type, 'x');
    expect(found.single.name, 'T');
    expect(found.single.values, {
      'name': 'A and B',
      'set_name': '1999',
      'variant': 'Holo',
      'language': 'b',
    });
  });

  test('A rule keeps the text after a mark, and else the constant', () async {
    final type = typeWith({
      'search': {
        'url': 'https://api.example.com/{query}',
        'items': '*',
        'name': 'n',
        'fields': {
          'variant': {
            'path': 'code',
            'after': '_',
            'const': 'normal',
            'replace': {'p1': 'Holo'},
          },
        },
      },
    });
    final found = await LookupClient(
      SavedTransport({
        // The client removes the quotation mark.
        'https://api.example.com/x': {
          'a': {'n': '1', 'code': 'OP-1_p1'},
          'b': {'n': '2', 'code': 'OP-1'},
        },
      }),
    ).search(type, '"x"');
    expect(found.map((f) => f.values['variant']), ['Holo', 'Normal']);
  });

  test('A type can have more than one source', () async {
    final one = typeWith({'search': search}).lookups.single.toJson();
    final type = TypeDef.fromJson({
      ...typeJson(),
      'lookup': [
        {...one, 'source': 'No search'}..remove('search'),
        one,
      ],
    });
    expect(TypeDef.fromJson(type.toJson()).lookups, hasLength(2));
    final net = SavedTransport({
      'https://api.example.com/cards?q=x': {
        'data': [
          {'id': '1', 'name': 'One'},
        ],
      },
    });
    expect(await LookupClient(net).search(type, 'x'), hasLength(1));
    expect(
      () => TypeDef.fromJson({
        ...typeJson(),
        'lookup': [one, one, one, one],
      }),
      throwsA(isA<InvalidFileException>()),
    );
  });

  test('Private addresses are not public', () {
    for (final address in [
      '127.0.0.1', '10.0.0.1', '172.16.0.1', '192.168.1.1', '169.254.1.1', //
      '100.64.0.1', '0.0.0.0', '224.0.0.1', '255.255.255.255', '::1', '::',
      'fe80::1', 'fd00::1', '::ffff:192.168.1.1', '64:ff9b::a00:1',
      '2002:c0a8:101::1', '2001:db8::1', 'ff02::1',
    ]) {
      expect(
        isPublicAddress(InternetAddress(address)),
        isFalse,
        reason: address,
      );
    }
    for (final address in [
      '1.1.1.1', '172.32.0.1', '100.128.0.1', '2606:4700::1111', //
      '::ffff:1.1.1.1', '64:ff9b::101:101',
    ]) {
      expect(
        isPublicAddress(InternetAddress(address)),
        isTrue,
        reason: address,
      );
    }
  });

  test('The transport refuses http and a name of this computer', () async {
    final transport = HttpTransport(userAgent: 'test');
    addTearDown(transport.close);
    for (final address in ['http://example.com', 'https://localhost:1/']) {
      await expectLater(
        transport.send(LookupRequest(Uri.parse(address))),
        problem(LookupProblem.refused),
      );
    }
  });
}

class _PageTransport implements LookupTransport {
  _PageTransport(this.answer);
  final Object? Function(String body) answer;

  @override
  Future<LookupResponse> send(
    LookupRequest request, {
    int maxBytes = 0,
  }) async =>
      LookupResponse(200, utf8.encode(jsonEncode(answer(request.body!))));
}
