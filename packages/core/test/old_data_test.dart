import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Version 1.0.0 of the app made the files in `old-data`. Do not make them
/// again with a newer version.
void main() {
  final source = Directory('test/old-data');
  const names = [
    'Ænima', 'Łódź', 'Plain card', 'Pokémon', 'Straße', //
    'ポケモンカード', '青眼白龍',
  ];
  late Directory folder;
  late File file;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('kabinett');
    file = File('${folder.path}/kabinett.sqlite');
    final packed = File('${source.path}/kabinett.sqlite.gz').readAsBytesSync();
    file.writeAsBytesSync(gzip.decode(packed));
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Store> open() => Store.open(KabinettDatabase(NativeDatabase(file)));
  Future<List<String>> find(Store store, String typed) async => [
    for (final thing
        in await store.db.queryThings(ThingQuery(text: typed)).get())
      thing.title,
  ];

  /// Checks the items, and all that belongs to the item "Plain card".
  Future<void> check(Store store) async {
    expect(await find(store, ''), unorderedEquals(names));
    final plain =
        (await store.db.queryThings(const ThingQuery(text: 'Plain')).get())
            .single;
    expect(plain.values['set_name'], 'Old set');
    expect(plain.cover, isNotNull);
    expect(await store.db.select(store.db.copyValues).get(), hasLength(2));
    expect((await store.db.select(store.db.tags).getSingle()).name, 'Best');
    expect((await store.db.totals()).value, const [Money(999, 'EUR')]);
    for (final (typed, name) in const [
      ('白龍', '青眼白龍'),
      ('カード', 'ポケモンカード'),
      ('strasse', 'Straße'),
      ('aenima', 'Ænima'),
      ('lodz', 'Łódź'),
      ('pokemon', 'Pokémon'),
    ]) {
      expect(await find(store, typed), [name], reason: typed);
    }
  }

  test('a database of an old version opens, and the search is new', () async {
    final before = Directory('${folder.path}/before');
    const version = KabinettDatabase.currentSchema;
    expect(await copyBeforeMigration(file, before, version), isNotNull);
    final store = await open();
    await check(store);
    final trash = await Library(store).trash().get();
    expect(trash.single.title, 'In the trash');
    expect(await find(store, 'trash'), isEmpty);
    final print = await store.fingerprint();
    await store.close();

    // The second start changes nothing.
    expect(await copyBeforeMigration(file, before, version), isNull);
    final again = await open();
    await check(again);
    expect(await again.fingerprint(), print);
    await again.close();
  });

  test('a stop in the middle of an update loses nothing', () async {
    // The app stopped after the new index, and before the new version number.
    await (await open()).close();
    final raw = await open();
    await raw.db.customStatement('PRAGMA user_version = 1');
    await raw.close();
    final store = await open();
    await check(store);
    await store.close();
  });

  test('a backup of an old version opens', () async {
    final store = await openStore();
    addTearDown(store.close);
    final photos = PhotoFolder(Directory('${folder.path}/photos'));
    final backups = Backups(FolderPlace(Directory('${source.path}/backup')));
    final info = (await backups.list()).single;
    final (result, missing) = await backups.restore(
      info,
      store,
      photos,
      RestoreMode.bringBack,
    );
    expect(result.broughtBack, greaterThan(names.length));
    expect(missing, 0);
    await check(store);
  });

  test('an old version can read a new backup', () async {
    final store = await open();
    addTearDown(store.close);
    final place = Directory('${folder.path}/backup')..createSync();
    final info = await Backups(FolderPlace(place)).make(
      store,
      PhotoFolder(Directory('${folder.path}/photos')),
      BackupReason.manual,
      work: Directory('${folder.path}/work')..createSync(),
    );
    final packed = File('${place.path}/${info.path}/data.json.gz');
    final data = jsonDecode(
      utf8.decode(gzip.decode(packed.readAsBytesSync())),
    ) as Map<String, Object?>;
    // Version 1.0.0 refuses a file with a higher number.
    expect((data['formatVersion'], data['schema']), (1, 1));
  });
}
