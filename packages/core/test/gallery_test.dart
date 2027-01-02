import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

const ann = GalleryAccount(1, 'ann');
const bob = GalleryAccount(2, 'bob');
const listId = '22222222-2222-4222-8222-222222222222';
const otherId = '33333333-3333-4333-8333-333333333333';

Uint8List file(Object? json) => utf8.encode(jsonEncode(json));

Map<String, Object?> type([Map<String, Object?> change = const {}]) => {
  ...typeJson(),
  'author': 'Ann',
  'about': 'Cards for a test.',
  ...change,
};

Map<String, Object?> checklist([Map<String, Object?> change = const {}]) => {
  'checklistVersion': 1,
  'id': listId,
  'version': 1,
  'name': 'Base',
  'author': 'Ann',
  'typeId': cardTypeId,
  'entries': [
    {
      'id': otherId,
      'label': 'First',
      'values': {'name': 'First'},
    },
  ],
  ...change,
};

void main() {
  /// The gallery with one type of Ann.
  Map<String, Uint8List> gallery() => {
    'README.md': utf8.encode('Text'),
    'types/cards.json': file(type()),
    'owners.json': file({cardTypeId: ann.toJson()}),
  };

  SubmissionReport submit(
    Map<String, Uint8List?> change, {
    GalleryAccount by = ann,
    List<TypeDef> builtIn = const [],
  }) {
    final before = gallery();
    final after = {...before};
    for (final MapEntry(:key, :value) in change.entries) {
      value == null ? after.remove(key) : after[key] = value;
    }
    return checkSubmission(
      before: before,
      after: after,
      author: by,
      builtIn: builtIn,
    );
  }

  Matcher refused(String text) => isA<SubmissionReport>().having(
    (r) => r.problems,
    'problems',
    contains(contains(text)),
  );
  final accepted = isA<SubmissionReport>().having(
    (r) => r.problems,
    'problems',
    isEmpty,
  );

  test('A new type and a new checklist are accepted', () {
    final report = submit({
      'types/other.json': file(type({'id': otherId, 'name': 'Other'})),
      'checklists/base.json': file(checklist()),
    }, by: bob);
    expect(report, accepted);
    expect(report.changes, hasLength(2));
    expect(report.changes.join(), contains('It contacts no host.'));
  });

  test('Only the owner changes, moves, or withdraws a type', () {
    final next = file(type({'version': 2, 'notes': 'Better.'}));
    expect(submit({'types/cards.json': next}), accepted);
    expect(submit({'types/cards.json': null}), accepted);
    expect(
      submit({'types/cards.json': next}, by: bob),
      refused('Only the account "ann"'),
    );
    expect(submit({'types/cards.json': null}, by: bob), refused('Only'));
    expect(
      submit({'types/cards.json': null, 'types/mine.json': next}, by: bob),
      refused('Only'),
    );
    expect(
      submit({
        'types/cards.json': file(type({'id': otherId})),
      }, by: bob),
      refused('Only'),
      reason: 'A new id in the same file removes the type of Ann',
    );
    expect(
      submit({'types/copy.json': next}, by: bob),
      refused('has the same id'),
    );
  });

  test('An account with the old name of the owner is not the owner', () {
    expect(
      submit({'types/cards.json': null}, by: const GalleryAccount(9, 'ann')),
      refused('Only'),
    );
  });

  test('Nobody takes the id of a type that is withdrawn', () {
    final before = gallery()..remove('types/cards.json');
    final report = checkSubmission(
      before: before,
      after: {...before, 'types/mine.json': file(type())},
      author: bob,
    );
    expect(report, refused('Only the account "ann"'));
  });

  test('An update needs a higher version and a note', () {
    final same = submit({
      'types/cards.json': file(type({'name': 'New'})),
    });
    expect(same, refused('more than 1'));
    expect(same, refused('"notes"'));
  });

  test('A submission cannot change a different file', () {
    for (final path in [
      'owners.json',
      'index.json',
      'README.md',
      '.github/workflows/check.yml',
      'types/../owners.json',
      'types/sub/a.json',
      'types/UPPER.json',
      'types/a.json.sh',
      'types/a\n::set-output.json',
    ]) {
      final report = submit({path: utf8.encode('{}')});
      expect(report, refused('can change only files'), reason: path);
      expect(report.problems.join(), isNot(contains('\n')));
    }
    expect(submit({}), refused('changes no file'));
    expect(
      submit({for (var i = 0; i < 11; i++) 'types/a$i.json': file(type())}),
      refused('The limit is'),
    );
  });

  test('A bad file is refused with its name', () {
    for (final bad in <Uint8List>[
      utf8.encode('not json'),
      Uint8List.fromList([0xff, 0xfe, 0x00]),
      file(type({'id': otherId, 'script': 'x'})),
      file({
        ...type(),
        'id': otherId,
        'card': {'title': 'nothing'},
      }),
      utf8.encode('[' * 100000),
    ]) {
      expect(submit({'types/bad.json': bad}), refused('types/bad.json'));
    }
  });

  test('Hidden characters, empty texts, and built-in ids are refused', () {
    Uint8List other(Map<String, Object?> change) =>
        file(type({'id': otherId, ...change}));
    for (final sign in [
      '\u202e', '\u061c', '\u00ad', '\u180e', '\u3164', '\u{e0041}', //
    ]) {
      expect(
        submit({
          'types/a.json': other({'name': 'A${sign}B'}),
        }),
        refused('cannot see'),
        reason: sign.runes.first.toRadixString(16),
      );
    }
    final joined = submit({
      'types/a.json': other({'name': 'A \u{1f469}\u200d\u{1f467}'}),
    });
    expect(joined, accepted);
    expect(joined.changes.join(), contains('Look at the names'));
    final plain = submit({
      'types/a.json': other({'name': '\u{1f600} Gelb'}),
    });
    expect(plain, accepted);
    expect(plain.changes.join(), isNot(contains('Look at the names')));
    expect(
      submit({
        'types/a.json': other({'author': ''}),
      }),
      refused('author'),
    );
    expect(
      submit({
        'types/a.json': other({'about': ' '}),
      }),
      refused('about'),
    );
    expect(
      submit(
        {'types/a.json': other({})},
        builtIn: [
          TypeDef.fromJson(type({'id': otherId})),
        ],
      ),
      refused('built-in'),
    );
  });

  test('A checklist with the data of a source is refused', () {
    expect(
      submit({
        'checklists/a.json': file(checklist({'source': 'A source'})),
      }),
      refused('cannot publish'),
    );
  });

  test('A checklist must agree with its type', () {
    expect(
      submit({
        'checklists/a.json': file(checklist({'typeId': otherId})),
      }),
      refused('not in the gallery'),
    );
    expect(
      submit({
        'checklists/a.json': file(
          checklist({
            'entries': [
              {
                'id': otherId,
                'label': 'First',
                'values': {'nothing': 1},
              },
            ],
          }),
        ),
      }),
      refused('no field "nothing"'),
    );
  });

  test('The command writes an index that the app reads', () async {
    final root = await Directory.systemTemp.createTemp('kabinett_gallery');
    addTearDown(() => root.delete(recursive: true));
    for (final MapEntry(:key, :value) in {
      'types/cards.json': file(type()),
      'checklists/base.json': file(checklist()),
      'owners.json': file({cardTypeId: ann.toJson()}),
    }.entries) {
      final each = File('${root.path}/$key');
      await each.parent.create(recursive: true);
      await each.writeAsBytes(value);
    }
    Future<ProcessResult> run(List<String> arguments) => Process.run(
      Platform.resolvedExecutable,
      ['run', 'bin/kabinett_check.dart', ...arguments],
    );
    final made = await run([
      'index', '--root', root.path, '--number', '2', '--login', 'bob', //
    ]);
    expect(made.exitCode, 0, reason: '${made.stdout}${made.stderr}');
    final index = GalleryIndex.parse(
      await File('${root.path}/index.json').readAsString(),
    );
    expect(
      {for (final e in index.entries) e.name: e.owner},
      {'Test cards': 'ann', 'Base': 'bob'},
    );
    final entry = index.entries.first;
    final data = await File('${root.path}/${entry.path}').readAsBytes();
    entry.check(data);
    expect(
      () => entry.check([...data, 32]),
      throwsA(isA<InvalidFileException>()),
    );

    await Link('${root.path}/types/link.json').create('/etc/hosts');
    final linked = await run(['files', '${root.path}/types/cards.json']);
    expect(linked.exitCode, 0);
    final refusedLink = await run([
      'index', '--root', root.path, '--number', '2', '--login', 'bob', //
    ]);
    expect(refusedLink.exitCode, 1);
    expect('${refusedLink.stdout}', contains('A link is not permitted'));
    // This test starts the command three times, and Windows is slow at that.
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('An entry of a new kind does not hide the other entries', () {
    final entry = {
      'kind': 'type',
      'id': cardTypeId,
      'version': 1,
      'name': 'Cards',
      'path': 'types/cards.json',
      'sha256': '0' * 64,
      'bytes': 10,
    };
    GalleryIndex read(Object? second) => GalleryIndex.parse(
      jsonEncode({
        'galleryVersion': 1,
        'entries': [entry, second],
      }),
    );
    final index = read({'kind': 'pack', 'id': 'x', 'parts': 3});
    expect(index.entries.map((e) => e.name), ['Cards']);
    expect(() => read({...entry, 'kind': 4}), throwsA(anything));
    expect(() => read({...entry, 'id': 'x'}), throwsA(anything));
  });

  test('Two names with no Latin letters have two paths', () {
    String path(String name, [String id = otherId]) =>
        GalleryLinks.pathFor(GalleryKind.type, name, id: id);
    expect(path('Münzen'), 'types/munzen.json');
    expect(path('切手'), 'types/my-type-33333333.json');
    expect(path('硬貨', listId), 'types/my-type-22222222.json');
    expect(path('切手 2'), 'types/2-33333333.json');
  });

  test('The links to GitHub hold the file, or say that it is too long', () {
    const links = GalleryLinks('owner/repo');
    final path = GalleryLinks.pathFor(
      GalleryKind.type,
      'Pokémon & Friends!',
      id: otherId,
    );
    expect(path, 'types/pokemon-friends.json');
    final short = links.submit(path, '{"a": 1}');
    expect(short.fits, isTrue);
    expect(short.uri.queryParameters, {'filename': path, 'value': '{"a": 1}'});
    final long = links.submit(path, 'x' * 9000);
    expect(long.fits, isFalse);
    expect(long.uri.queryParameters, {'filename': path});
  });
}
