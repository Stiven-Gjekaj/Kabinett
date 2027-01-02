import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:kabinett_core/src/reader.dart' show gunzip;
import 'package:path/path.dart' as p;
import 'package:sodium/sodium_sumo.dart';
import 'package:test/test.dart';

import 'support.dart' hide addCollection, addCopy, addThing;

Uint8List picture(int red, {int side = 40}) {
  final image = img.Image(width: side, height: side ~/ 2)
    ..clear(img.ColorRgb8(red, 20, 30));
  image.exif.gpsIfd['GPSLatitudeRef'] = 'N';
  image.exif.imageIfd['Make'] = 'SecretCamera';
  return img.encodeJpg(image);
}

/// An app in a folder of its own.
class TestApp {
  TestApp._(this.folder, this.store);

  static Future<TestApp> open(TestWall wall) async => TestApp._(
    await Directory.systemTemp.createTemp('kabinett'),
    await openStore(wall),
  );

  final Directory folder;
  final Store store;
  late final library = Library(store);
  late final photos = PhotoFolder(Directory('${folder.path}/photos'));
  late final work = Directory('${folder.path}/work');

  Future<List<ThingSummary>> things() =>
      store.db.queryThings(const ThingQuery()).get();

  Future<List<String>> titles() async => [
    for (final thing in await things()) thing.title,
  ];

  Future<void> close() async {
    await store.close();
    await folder.delete(recursive: true);
  }
}

/// A folder in which some files fail. The key is a part of the name.
class FaultyPlace extends FolderPlace {
  FaultyPlace(super.root, this.faults);

  final Map<String, Exception> faults;

  void _check(String name) {
    for (final MapEntry(:key, :value) in faults.entries) {
      if (name.contains(key)) throw value;
    }
  }

  @override
  Future<Uint8List?> read(String name) async {
    _check(name);
    return super.read(name);
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    _check(name);
    await super.write(name, bytes);
  }
}

/// A folder that stops after the first file when it deletes a backup.
class StoppedDelete extends FolderPlace {
  StoppedDelete(super.root);

  @override
  Future<void> delete(String name) async {
    final data = '$name/data.json.gz';
    if (!File('${root.path}/$data').existsSync()) return super.delete(name);
    await super.delete(data);
    throw const FileSystemException('The app stopped');
  }
}

Set<String> filesIn(Directory folder) => {
  for (final each in folder.listSync(recursive: true))
    if (each is File) each.path,
};

void main() {
  late TestWall wall;
  late TestApp app;
  late String cards;
  late String first;
  late String second;
  late String copy;
  late String box;
  late String hash;

  setUp(() async {
    wall = TestWall();
    app = await TestApp.open(wall);
    cards = await app.library.addCollection(cardType(), 'Cards');
    first = await app.library.addThing(cards, {'name': 'First', 'power': 5});
    second = await app.library.addThing(cards, {'name': 'Second'});
    copy = (await app.library.copiesOf(first)).single.id;
    box = await app.library.addLocation('Box');
    await app.library.editCopy(copy, {
      'location': box,
      'notes': 'My note',
      'paid': const Money(1250, 'EUR').toJson(),
    });
    await app.library.setTag([first], await app.library.tag('Best'), true);
    await app.library.lend(copy, borrower: 'Ana', date: '2026-12-01');
    hash = await app.photos.add(picture(200));
    await app.library.addPhoto(first, RecordKind.thing, hash);
    wall.advance();
    await app.library.editThing(first, {'power': 6});
    wall.advance();
  });
  tearDown(() => app.close());

  group('a photo', () {
    test('loses the camera and the location', () {
      final bytes = app.photos.file(hash).readAsBytesSync();
      expect(latin1.decode(picture(1)), contains('SecretCamera'));
      expect(latin1.decode(bytes), isNot(contains('SecretCamera')));
      expect(img.decodeJpg(bytes)!.exif.gpsIfd.isEmpty, isTrue);
      expect(app.photos.thumbnail(hash).existsSync(), isTrue);
    });

    test('becomes smaller', () async {
      final big = cleanPhoto(picture(1, side: 4000));
      final image = img.decodeJpg(big)!;
      expect((image.width, image.height), (photoSide, photoSide ~/ 2));
    });

    test('that is not a picture is refused', () {
      expect(
        () => cleanPhoto(utf8.encode('not a picture')),
        throwsA(isA<InvalidFileException>()),
      );
    });

    test('goes away when nothing uses it', () async {
      final other = await app.photos.add(picture(10));
      await app.photos.removeUnused(app.store);
      expect(app.photos.has(hash), isTrue);
      expect(app.photos.has(other), isFalse);
    });
  });

  group('a full export', () {
    late File zip;
    setUp(() async {
      zip = File('${app.folder.path}/out.zip');
      await exportBundle(app.store, app.photos, zip, work: app.work);
    });

    Future<OpenedBundle> open(TestApp into, [File? file]) =>
        OpenedBundle.open(file ?? zip, work: into.work);

    test('gives the same data and photos in an empty app', () async {
      final other = await TestApp.open(wall);
      final bundle = await open(other);
      await bundle.apply(other.store, other.photos);
      await bundle.close();
      expect(await other.store.fingerprint(), await app.store.fingerprint());
      expect(
        other.photos.file(hash).readAsBytesSync(),
        app.photos.file(hash).readAsBytesSync(),
      );
      Future<List<Map<String, Object?>>> history(Store store) async => [
        for (final row
            in await store.db
                .customSelect(
                  'SELECT record_id, field, old_value, new_value, stamp, lost '
                  'FROM changes ORDER BY 1, 2, 5',
                )
                .get())
          row.data,
      ];
      expect(await history(other.store), await history(app.store));
      expect((await other.things()).map((t) => t.cover), [hash, null]);
      expect(other.work.listSync(), isEmpty);
      await other.close();
    });

    test('holds the type as a file that installs alone', () {
      final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
      final type = archive.firstWhere((f) => f.name.startsWith('types/'));
      final parsed = TypeDef.parse(utf8.decode(type.content));
      expect(parsed.id, cardTypeId);
      expect(archive.map((f) => f.name), contains('photos/$hash.jpg'));
    });

    test('holds a type with many hidden fields as a file that opens', () async {
      await app.library.installType(
        manyHiddenFields().copyWith(
          id: '44444444-4444-4444-8444-444444444444',
          name: 'Many',
        ),
      );
      await exportBundle(app.store, app.photos, zip, work: app.work);
      final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
      final file = archive.firstWhere((f) => f.name.contains('44444444'));
      expect(TypeDef.parse(utf8.decode(file.content)).thingFields, isNotEmpty);
    });

    test('of the same data two times changes nothing', () async {
      final before = await app.store.fingerprint();
      for (var i = 0; i < 2; i++) {
        final bundle = await open(app);
        expect((await bundle.preview(app.store)).isEmpty, isTrue);
        await bundle.apply(app.store, app.photos);
        await bundle.close();
      }
      expect(await app.store.fingerprint(), before);
    });

    test('merges, and shows the changes first', () async {
      await app.library.editThing(first, {'power': 7});
      final bundle = await open(app);
      final other = await TestApp.open(wall);
      final into = await open(other);
      await into.apply(other.store, other.photos);
      await into.close();
      wall.advance();
      await other.library.editThing(second, {'power': 9});
      await other.library.addThing(cards, {'name': 'Third'});
      final file = File('${other.folder.path}/out.zip');
      await exportBundle(other.store, other.photos, file, work: other.work);
      final merge = await open(app, file);
      final before = await app.store.fingerprint();
      final preview = await merge.preview(app.store);
      expect(preview.examples['added'], ['Third']);
      expect(preview.changed, greaterThan(0));
      expect(await app.store.fingerprint(), before);
      await merge.apply(app.store, app.photos);
      final things = await app.things();
      expect(things.map((t) => t.title), ['First', 'Second', 'Third']);
      expect(things[0].values['power'], 7);
      expect(things[1].values['power'], 9);
      await bundle.close();
      await merge.close();
      await other.close();
    });

    test('with a password needs that password', () async {
      final sodium = await SodiumSumoInit.init();
      final sealed = File('${app.folder.path}/sealed.kabinett');
      await exportBundle(
        app.store,
        app.photos,
        sealed,
        work: app.work,
        sodium: sodium,
        password: 'open sesame',
      );
      expect(
        latin1.decode(sealed.readAsBytesSync()),
        isNot(contains('PK\x03\x04')),
      );
      final other = await TestApp.open(wall);
      for (final wrong in [null, 'wrong']) {
        await expectLater(
          OpenedBundle.open(
            sealed,
            work: other.work,
            sodium: sodium,
            password: wrong,
          ),
          throwsA(isA<WrongPasswordException>()),
        );
      }
      final bundle = await OpenedBundle.open(
        sealed,
        work: other.work,
        sodium: sodium,
        password: 'open sesame',
      );
      await bundle.apply(other.store, other.photos);
      await bundle.close();
      expect(await other.titles(), ['First', 'Second']);
      await other.close();
    });

    test('can stop halfway', () async {
      final cancel = Cancel()..stop();
      await expectLater(
        OpenedBundle.open(zip, work: app.work, cancel: cancel),
        throwsA(isA<CancelledException>()),
      );
      expect(app.work.listSync(), isEmpty);
    });

    test('that the user stops leaves no file', () async {
      await app.library.addThings(cards, [
        for (var i = 0; i < 5000; i++)
          (
            values: <String, Object?>{'name': 'Card $i', 'set_name': 'x' * 300},
            copies: 1,
            wanted: false,
            copyFields: const <String, Object?>{},
          ),
      ]);
      final cancel = Cancel();
      var files = 0;
      await expectLater(
        exportBundle(
          app.store,
          app.photos,
          File('${app.folder.path}/out.zip'),
          work: app.work,
          cancel: cancel,
          onProgress: (_) {
            files = app.work.listSync().length;
            cancel.stop();
          },
        ),
        throwsA(isA<CancelledException>()),
      );
      // The copy of the database, the zip, and the data.
      expect(files, 3);
      expect(app.work.listSync(), isEmpty);
    });

    test('with a fault in the last step leaves the data as it was', () async {
      final other = await TestApp.open(wall);
      await other.store.db.customStatement(
        'CREATE TRIGGER fault BEFORE INSERT ON changes '
        "BEGIN SELECT raise(ABORT, 'fault'); END",
      );
      final bundle = await open(other);
      await expectLater(
        bundle.apply(other.store, other.photos),
        throwsA(anything),
      );
      expect(await other.things(), isEmpty);
      expect(await isEmptyStore(other.store), isTrue);
      expect(await other.photos.all(), isEmpty);
      await other.close();
    });
  });

  group('a hostile archive', () {
    late Map<String, List<int>> good;
    setUp(() async {
      final zip = File('${app.folder.path}/out.zip');
      await exportBundle(app.store, app.photos, zip, work: app.work);
      good = {
        for (final file in ZipDecoder().decodeBytes(zip.readAsBytesSync()))
          file.name: file.content,
      };
    });

    Future<void> refuse(
      Map<String, List<int>> files, {
      ArchiveFile? extra,
      List<int> Function(List<int> zip)? change,
    }) async {
      final archive = Archive();
      for (final MapEntry(:key, :value) in files.entries) {
        archive.add(ArchiveFile.bytes(key, value));
      }
      if (extra != null) archive.add(extra);
      final bytes = ZipEncoder().encodeBytes(archive);
      final file = File('${app.folder.path}/bad.zip')
        ..writeAsBytesSync(change?.call(bytes) ?? bytes);
      final other = await TestApp.open(wall);
      await expectLater(
        OpenedBundle.open(file, work: other.work),
        throwsA(isA<InvalidFileException>()),
      );
      expect(other.work.listSync(), isEmpty);
      await other.close();
    }

    Map<String, Object?> data() =>
        jsonDecode(utf8.decode(good['data.json']!)) as Map<String, Object?>;
    Map<String, List<int>> withData(Map<String, Object?> json) => {
      ...good,
      'data.json': utf8.encode(jsonEncode(json)),
    };

    test('with a name outside its folder', () async {
      for (final name in [
        '../evil.jpg',
        'photos/../../evil.jpg',
        '/etc/evil',
        r'photos\..\evil.jpg',
        'photos/${'a' * 63}.jpg',
        'C:/evil',
      ]) {
        await refuse({
          ...good,
          name: [1],
        });
      }
    });

    test(
      'with a link',
      () => refuse(
        good,
        extra: ArchiveFile.symlink('photos/${'b' * 64}.jpg', '/etc/passwd'),
      ),
    );

    test(
      'with a photo that does not match its name',
      () => refuse({
        ...good,
        'photos/${'c' * 64}.jpg': [1, 2, 3],
      }),
    );

    test('that becomes too large', () async {
      await refuse({
        ...good,
        'photos/${'d' * 64}.jpg': Uint8List(maxPhotoBytes + 1),
      });
      await refuse({...good, 'manifest.json': Uint8List(1 << 20)});
    });

    test('that is cut or that is no zip', () async {
      await refuse(good, change: (zip) => zip.sublist(0, zip.length ~/ 2));
      await refuse(good, change: (_) => utf8.encode('hello'));
      await refuse({...good}..remove('data.json'));
    });

    test('with data that is not correct', () async {
      final bad = <void Function(Map<String, Object?>)>[
        (json) => json['formatVersion'] = 99,
        (json) => json['schema'] = 99,
        (json) => json['surprise'] = 1,
        (json) => json['records'] = 'x',
        (json) => (json['records']! as List).add({'id': 'x'}),
        (json) => ((json['records']! as List).first as Map)['id'] = '../x',
        (json) => ((json['records']! as List).first as Map)['kind'] = 'virus',
        (json) {
          final records = json['records']! as List;
          records.add(records.first);
        },
        (json) {
          final fields = ((json['records']! as List).first as Map)['fields'];
          (fields as Map)["x'; DROP"] = [1, 'y'];
        },
        (json) {
          final fields =
              ((json['records']! as List).first as Map)['fields'] as Map;
          (fields.values.first as List)[1] = 'not a stamp';
        },
      ];
      for (final change in bad) {
        final json = data();
        change(json);
        await refuse(withData(json));
      }
    });

    test('from a clock in the future changes nothing', () async {
      final json = data();
      final record = (json['records']! as List).last as Map;
      ((record['fields'] as Map).values.first as List)[1] =
          'ffffffffffff-000000-${'0' * 8}-0000-4000-8000-${'0' * 12}';
      final archive = Archive();
      withData(json).forEach((n, b) => archive.add(ArchiveFile.bytes(n, b)));
      final file = File('${app.folder.path}/future.zip')
        ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
      final other = await TestApp.open(wall);
      final bundle = await OpenedBundle.open(file, work: other.work);
      await expectLater(
        bundle.apply(other.store, other.photos),
        throwsA(isA<ClockDriftException>()),
      );
      expect(await isEmptyStore(other.store), isTrue);
      expect(await other.photos.all(), isEmpty);
      await bundle.close();
      await other.close();
    });
  });

  test('packed data stops at its limit', () {
    final packed = Uint8List.fromList(gzip.encode(Uint8List(200000)));
    expect(gunzip(packed, 200000), hasLength(200000));
    expect(() => gunzip(packed, 199999), throwsA(isA<InvalidFileException>()));
    expect(
      () => gunzip(Uint8List.fromList([1, 2, 3, 4]), 10),
      throwsFormatException,
    );
  });

  group('a backup', () {
    late Directory outside;
    late Backups backups;
    setUp(() async {
      outside = await Directory('${app.folder.path}/outside').create();
      backups = Backups(FolderPlace(outside));
    });

    Future<BackupInfo> make([
      BackupReason reason = BackupReason.daily,
      String? keep,
    ]) {
      wall.advance(const Duration(days: 1));
      return backups.make(
        app.store,
        app.photos,
        reason,
        work: app.work,
        now: wall.now,
        keep: keep,
      );
    }

    test('restores all in a new install', () async {
      await make();
      final other = await TestApp.open(wall);
      final info = (await Backups(FolderPlace(outside)).list()).single;
      expect((info.things, info.copies), (2, 2));
      expect(info.photos, {hash});
      final (result, missing) = await backups.restore(
        info,
        other.store,
        other.photos,
        RestoreMode.bringBack,
      );
      expect(result.broughtBack, greaterThan(2));
      expect(missing, 0);
      expect(await other.store.fingerprint(), await app.store.fingerprint());
      expect(other.photos.has(hash), isTrue);
      await other.close();
    });

    test('shares the photos, and only the last seven stay', () async {
      final extra = await app.photos.add(picture(90));
      await app.library.addPhoto(second, RecordKind.thing, extra);
      await make();
      await app.store.purge([second]);
      for (var i = 0; i < 9; i++) {
        await make();
      }
      await make(BackupReason.beforeImport);
      final list = await backups.list();
      expect(
        list.where((each) => each.reason == BackupReason.daily).length,
        keptBackups,
      );
      expect(list.first.reason, BackupReason.beforeImport);
      final device = app.store.deviceId.substring(0, 8);
      final photos = Directory('${outside.path}/Kabinett-$device/photos')
          .listSync();
      expect(photos.single.path, endsWith('$hash.jpg'));
    });

    test('opens again after a text that is too long', () async {
      await expectLater(
        app.library.editCopy(copy, {'notes': 'x' * 2000001}),
        throwsA(isA<InvalidFileException>()),
      );
      await app.library.editCopy(copy, {'notes': 'x' * 2000000});
      await make();
      final other = await TestApp.open(wall);
      await backups.restore(
        (await backups.list()).single,
        other.store,
        other.photos,
        RestoreMode.bringBack,
      );
      expect(await other.store.fingerprint(), await app.store.fingerprint());
      await other.close();
    });

    test('gives back a long note of version 1.0.0', () async {
      // That version had no limit for a note.
      final note = 'x' * 250000;
      final stamp = app.store.clock.next();
      await app.store.merge([
        RecordPatch(copy, RecordKind.copy, {
          'notes': (value: note, stamp: stamp),
        }),
      ], const []);
      await make();
      await app.library.editCopy(copy, {'notes': 'short'});
      await backups.restore(
        (await backups.list()).single,
        app.store,
        app.photos,
        RestoreMode.match,
      );
      final row = (await app.library.copiesOf(first))
          .singleWhere((each) => each.id == copy);
      expect(row.notes, note);
    });

    test('that the user selected stays while a new one comes', () async {
      for (var i = 0; i < keptBackups; i++) {
        await make(BackupReason.manual);
        if (i == 0) await app.photos.remove(await app.store.purge([first]));
      }
      final selected = (await backups.list()).last;
      await make(BackupReason.beforeRestore, selected.path);
      expect(await backups.list(), hasLength(keptBackups + 1));
      final (_, missing) = await backups.restore(
        selected,
        app.store,
        app.photos,
        RestoreMode.bringBack,
      );
      expect(missing, 0);
      expect(app.photos.has(hash), isTrue);
      expect(await app.titles(), ['First', 'Second']);
      await make(BackupReason.manual);
      expect(await backups.list(), hasLength(keptBackups));
    });

    test('go in a folder with the name of the app', () async {
      await make();
      final name = p.basename(outside.listSync().single.path);
      expect(name, startsWith('Kabinett-'));
    });

    test('that is not complete does not show', () async {
      final info = await make();
      File('${outside.path}/${info.path}/manifest.json').deleteSync();
      expect(await backups.list(), isEmpty);
    });

    test('with damage changes nothing', () async {
      final info = await make();
      final file = File('${outside.path}/${info.path}/data.json.gz');
      file.writeAsBytesSync(file.readAsBytesSync()..[100] ^= 1);
      final before = await app.store.fingerprint();
      await expectLater(
        backups.restore(info, app.store, app.photos, RestoreMode.match),
        throwsA(isA<InvalidFileException>()),
      );
      expect(await app.store.fingerprint(), before);
    });

    test('with a photo that does not open restores the others', () async {
      for (final red in [10, 90]) {
        final extra = await app.photos.add(picture(red));
        await app.library.addPhoto(second, RecordKind.thing, extra);
      }
      final info = await make();
      for (final fault in <Exception>[
        const FileSystemException('No permission'),
        const BackupPlaceException(),
      ]) {
        final other = await TestApp.open(wall);
        final place = FaultyPlace(outside, {hash: fault});
        final (_, missing) = await Backups(place)
            .restore(info, other.store, other.photos, RestoreMode.bringBack);
        expect(missing, 1);
        expect(await other.photos.all(), info.photos.difference({hash}));
        await other.close();
      }
    });

    test('that does not open now does not hide or stop the others', () async {
      final closed = await make();
      await app.photos.remove(await app.store.purge([first]));
      backups = Backups(
        FaultyPlace(outside, {closed.path: const BackupPlaceException()}),
      );
      await expectLater(backups.list(), throwsA(isA<BackupPlaceException>()));
      for (var i = 0; i < keptBackups; i++) {
        await make();
      }
      expect(await backups.list(), hasLength(keptBackups));
      // It is still there with its photo when the folder works again.
      backups = Backups(FolderPlace(outside));
      expect((await backups.list()).last.path, closed.path);
      final (_, missing) = await backups.restore(
        closed,
        app.store,
        app.photos,
        RestoreMode.bringBack,
      );
      expect(missing, 0);
    });

    test(
      'writes a photo again that the folder does not hold in full',
      () async {
        final info = await make();
        final photo = File('${outside.path}/${info.device}/photos/$hash.jpg');
        final bytes = photo.readAsBytesSync();
        photo.writeAsBytesSync([]);
        await make();
        expect(photo.readAsBytesSync(), bytes);
      },
    );

    test('does not write a photo again that is there', () async {
      await make();
      const closed = BackupPlaceException();
      backups = Backups(FaultyPlace(outside, {'photos/': closed}));
      expect((await make()).photos, {hash});
    });

    test('keeps a photo that is not in the app now', () async {
      await make();
      await app.photos.remove([hash]);
      for (var i = 0; i < keptBackups; i++) {
        await make();
      }
      final info = (await backups.list()).last;
      final (_, missing) = await backups.restore(
        info,
        app.store,
        app.photos,
        RestoreMode.bringBack,
      );
      expect(missing, 0);
      expect(app.photos.has(hash), isTrue);
    });

    test('stays, also if the others have a time in the future', () async {
      final now = wall.now;
      wall.now = now.add(const Duration(days: 3000));
      for (var i = 0; i < keptBackups; i++) {
        await make();
      }
      wall.now = now;
      final info = await make();
      expect((await backups.list()).last.path, info.path);
    });

    test('with a delete that stops halfway does not show', () async {
      for (var i = 0; i < keptBackups; i++) {
        await make();
      }
      final oldest = (await backups.list()).last;
      backups = Backups(StoppedDelete(outside));
      await expectLater(make(), throwsA(isA<FileSystemException>()));
      final shown = [for (final each in await backups.list()) each.path];
      expect(shown, hasLength(keptBackups));
      expect(shown, isNot(contains(oldest.path)));
    });

    test('that stops halfway leaves no files', () async {
      await make();
      final before = filesIn(outside);
      const full = FileSystemException('No space left on device');
      for (final file in ['data.json.gz', 'manifest.json']) {
        backups = Backups(FaultyPlace(outside, {file: full}));
        await expectLater(make(), throwsA(full));
        expect(filesIn(outside), before);
      }
    });

    test('file that does not get its name leaves no part', () async {
      final place = FolderPlace(outside);
      // A folder with the name of the file stops the last step.
      Directory('${outside.path}/photos/a.jpg').createSync(recursive: true);
      File('${outside.path}/photos/a.jpg/x').createSync();
      await expectLater(
        place.write('photos/a.jpg', Uint8List(10)),
        throwsA(isA<FileSystemException>()),
      );
      expect(await place.list('photos'), ['a.jpg']);
    });

    test('says when the outside folder is gone', () async {
      outside.deleteSync(recursive: true);
      await expectLater(make(), throwsA(isA<BackupPlaceException>()));
      await expectLater(backups.list(), throwsA(isA<BackupPlaceException>()));
    });

    for (final mode in RestoreMode.values) {
      test('keeps the tag of a saved view (${mode.name})', () async {
        final tag = await app.library.tag('Sorted');
        final view = newId();
        final query = ThingQuery(collectionId: cards, tagId: tag);
        await app.store.write([
          Edit(RecordKind.view, view, {
            'owner': cards,
            'name': 'Sorted ones',
            'definition': query.toJson(),
          }),
        ]);
        final info = await make();
        wall.advance();
        await app.store.purge([tag]);
        wall.advance();
        await backups.restore(info, app.store, app.photos, mode);
        final row = await app.store.db
            .select(app.store.db.savedViews)
            .getSingle();
        final now = ThingQuery.fromJson(jsonDecode(row.definition)).tagId;
        expect(now, isNot(tag));
        expect(now, await app.library.tag('Sorted'));
      });
    }

    group('with a linked device', () {
      late TestApp other;
      late BackupInfo info;

      Future<void> sync() async {
        await pass(app.store, other.store);
        await pass(other.store, app.store);
      }

      setUp(() async {
        other = await TestApp.open(wall);
        await sync();
        info = await make();
        wall.advance();
        // After the backup: one edit, one delete, one purge, one new item.
        await app.library.editThing(second, {'name': 'Second edited'});
        await app.library.addThing(cards, {'name': 'New'});
        await app.store.purge([first]);
        await app.store.write([Edit.delete(RecordKind.location, box)]);
        await app.photos.remove([hash]);
        wall.advance();
        await sync();
        expect(await other.titles(), ['New', 'Second edited']);
        wall.advance();
      });
      tearDown(() => other.close());

      test('brings back missing items and keeps newer edits', () async {
        final (result, missing) = await backups.restore(
          info,
          app.store,
          app.photos,
          RestoreMode.bringBack,
        );
        expect(result.isEmpty, isFalse);
        expect(missing, 0);
        await sync();
        for (final each in [app, other]) {
          final things = await each.things();
          expect(things.map((t) => t.title), ['First', 'New', 'Second edited']);
          expect(things.first.values['power'], 6);
          expect(things.first.cover, hash);
          expect(things.first.id, isNot(first));
          final copy = (await each.library.copiesOf(things.first.id)).single;
          expect(copy.notes, 'My note');
          expect(copy.locationId, box);
          expect(things.first.lent, isTrue);
          final tags = await each.store.db
              .select(each.store.db.thingTags)
              .get();
          expect(tags.single.thingId, things.first.id);
        }
        expect(await app.store.fingerprint(), await other.store.fingerprint());
        // The same restore again finds nothing to do.
        final (again, _) = await backups.restore(
          info,
          app.store,
          app.photos,
          RestoreMode.bringBack,
        );
        expect(again.isEmpty, isTrue);
      });

      test('makes all devices match the backup', () async {
        await backups.restore(info, app.store, app.photos, RestoreMode.match);
        await sync();
        for (final each in [app, other]) {
          expect(await each.titles(), ['First', 'Second']);
        }
        expect(await app.store.fingerprint(), await other.store.fingerprint());
        // The newer item is in the trash, not gone.
        final trash = await other.library.trash().get();
        expect(trash.map((t) => t.title), ['New']);
      });

      test('gives the same new ids on two devices', () async {
        for (final each in [app, other]) {
          await backups.restore(
            info,
            each.store,
            each.photos,
            RestoreMode.bringBack,
          );
          wall.advance();
        }
        await sync();
        expect(await other.titles(), ['First', 'New', 'Second edited']);
        expect(await app.store.fingerprint(), await other.store.fingerprint());
      });
    });
  });

  test('an erased item is not in the export or in a backup', () async {
    await app.library.editThing(first, {'name': 'Xylophone secret'});
    final orphans = await app.store.purge([first]);
    expect(orphans, {hash});
    await app.photos.remove(orphans);
    final zip = File('${app.folder.path}/out.zip');
    await exportBundle(app.store, app.photos, zip, work: app.work);
    final files = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final data = utf8.decode(
      files.firstWhere((f) => f.name == 'data.json').content,
    );
    expect(data, contains(first));
    expect(data, isNot(contains('Xylophone')));
    expect(files.any((f) => f.name.startsWith('photos/')), isFalse);
  });

  test('a copy of the database comes before a migration', () async {
    final file = File('${app.folder.path}/old.sqlite');
    await app.store.db.customStatement('VACUUM INTO ?', [file.path]);
    final folder = Directory('${app.folder.path}/before');
    const now = KabinettDatabase.currentSchema;
    expect(await copyBeforeMigration(file, folder, now), isNull);
    final copy = await copyBeforeMigration(file, folder, now + 1);
    expect(copy!.lengthSync(), greaterThan(1000));
  });

  test('a start that stops again and again leaves one copy', () async {
    final file = File('${app.folder.path}/old.sqlite');
    await app.store.db.customStatement('VACUUM INTO ?', [file.path]);
    final folder = Directory('${app.folder.path}/before')..createSync();
    const next = KabinettDatabase.currentSchema + 1;
    final other = File(p.join(folder.path, 'version-0-${newId()}.sqlite'))
      ..createSync();
    // The app stopped while it made the copy.
    for (final name in ['new.sqlite', 'new.sqlite-journal']) {
      File('${folder.path}/$name').writeAsBytesSync([1, 2, 3]);
    }
    await copyBeforeMigration(file, folder, next);
    final last = await copyBeforeMigration(file, folder, next);
    expect(filesIn(folder), {other.path, last!.path});
    expect(last.lengthSync(), greaterThan(1000));
  });

  test('a copy of the database goes away after 30 days', () async {
    final file = File('${app.folder.path}/old.sqlite');
    await app.store.db.customStatement('VACUUM INTO ?', [file.path]);
    final folder = Directory('${app.folder.path}/before');
    final now = DateTime(2026, 12, 29);
    await removeOldCopies(folder, now);
    final recent = (await copyBeforeMigration(
      file,
      folder,
      KabinettDatabase.currentSchema + 1,
    ))!..setLastModifiedSync(now.subtract(const Duration(days: 29)));
    final old = File('${folder.path}/version-0-${newId()}.sqlite')
      ..createSync()
      ..setLastModifiedSync(now.subtract(const Duration(days: 31)));
    final other = File('${folder.path}/mine.sqlite')..createSync();
    other.setLastModifiedSync(DateTime(2020));
    await removeOldCopies(folder, now);
    expect(old.existsSync(), isFalse);
    expect(recent.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
  });
}
