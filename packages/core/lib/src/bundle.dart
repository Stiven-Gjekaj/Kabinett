import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sodium/sodium_sumo.dart';
import 'package:sqlite3/sqlite3.dart';

import 'data_file.dart';
import 'database.dart';
import 'ids.dart';
import 'job.dart';
import 'photos.dart';
import 'reader.dart';
import 'sealed_file.dart';
import 'store.dart';
import 'text.dart';
import 'transfer.dart';
import 'type_def.dart';

/// The full export: one zip with all data, all types, and all photos.
///
///     manifest.json        the version of the format, and the counts
///     data.json            all records, deletion markers, and the history
///     types/NAME.json      a type file that the app can install alone
///     photos/HASH.jpg      the photos
const bundleFormatVersion = 1;

/// No bundle comes near these numbers.
const _maxEntries = 500000;
const _maxManifest = 64 * 1024;

final _photoName = RegExp(r'^photos/([0-9a-f]{64})\.jpg$');
final _typeName = RegExp(r'^types/[a-z0-9-]{1,80}\.json$');

/// Exports everything to [output]. With a [password], the file is encrypted.
Future<void> exportBundle(
  Store store,
  PhotoFolder photos,
  File output, {
  required Directory work,
  SodiumSumo? sodium,
  String? password,
  Report? onProgress,
  Cancel? cancel,
}) async {
  assert(password == null || sodium != null);
  final copy = await snapshot(store, work);
  final zip = File(p.join(work.path, 'export-${newId()}.zip'));
  try {
    await runJob(
      _writeJob(copy.path, photos.root.path, zip.path, DateTime.now()),
      onProgress: onProgress,
      cancel: cancel,
      parts: [_dataOf(zip.path)],
    );
    if (password == null) {
      await zip.copy(output.path);
    } else {
      await sealFile(sodium!, zip, output, password);
    }
  } finally {
    for (final each in [copy, zip]) {
      if (each.existsSync()) await each.delete();
    }
  }
}

/// The data has no password while the job writes it.
String _dataOf(String zip) => '$zip.json';

void Function(Report) _writeJob(
  String snapshotPath,
  String photoRoot,
  String output,
  DateTime made,
) => (report) {
  final photos = PhotoFolder(Directory(photoRoot));
  final data = File(_dataOf(output));
  final zip = ZipFileEncoder()..create(output, level: 6);
  try {
    final sink = data.openSync(mode: FileMode.write);
    final Set<String> hashes;
    try {
      hashes = writeDataFile(
        snapshotPath,
        sink.writeFromSync,
        made,
        (part) => report(part * 0.4),
      );
    } finally {
      sink.closeSync();
    }
    final present = hashes.where(photos.has).toList()..sort();
    final db = sqlite3.open(snapshotPath, mode: OpenMode.readOnly);
    final Map<String, String> types;
    int count(String table) =>
        db.select('SELECT count(*) FROM $table WHERE alive').first.values.first!
            as int;
    final counts = {
      'collections': count('collections'),
      'things': count('things'),
      'copies': count('copies'),
      'photos': present.length,
      'missingPhotos': hashes.length - present.length,
    };
    try {
      types = {
        for (final row in db.select(
          'SELECT id, name, definition FROM types WHERE alive',
        ))
          'types/${fileName(row['name'] as String)}-'
              '${(row['id'] as String).substring(0, 8)}.json': _pretty(
            TypeDef.forFile(
              jsonDecode(row['definition'] as String) as Map<String, Object?>,
            ),
          ),
      };
    } finally {
      db.close();
    }
    void addText(String name, String text) =>
        zip.addArchiveFile(ArchiveFile.string(name, text));
    addText(
      'manifest.json',
      _pretty({
        'app': 'Kabinett',
        'formatVersion': bundleFormatVersion,
        'made': made.toUtc().toIso8601String(),
        'counts': counts,
      }),
    );
    zip.addFileSync(data, 'data.json');
    types.forEach(addText);
    for (final (i, hash) in present.indexed) {
      zip.addFileSync(
        photos.file(hash),
        'photos/$hash.jpg',
        ZipFileEncoder.store,
      );
      report(0.4 + 0.6 * i / present.length);
    }
  } finally {
    zip.closeSync();
    if (data.existsSync()) data.deleteSync();
  }
  report(1);
};

String _pretty(Object? json) =>
    '${const JsonEncoder.withIndent('  ').convert(json)}\n';

/// Makes a name for a file that each platform accepts.
String fileName(String text) {
  final plain = foldText(text)
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (plain.isEmpty) return 'kabinett';
  return plain.length > 60 ? plain.substring(0, 60) : plain;
}

/// A bundle that passed each check, but that changed nothing yet.
class OpenedBundle {
  OpenedBundle._(this.data, this._staging, this.photos);

  final DataFile data;
  final Directory _staging;

  /// The hashes of the photos in the file.
  final Set<String> photos;

  /// Opens [input] and checks all of it.
  ///
  /// Throws an [InvalidFileException] or a [WrongPasswordException]. It writes
  /// only into a new folder inside [work].
  static Future<OpenedBundle> open(
    File input, {
    required Directory work,
    SodiumSumo? sodium,
    String? password,
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final staging = Directory(p.join(work.path, 'import-${newId()}'));
    await staging.create(recursive: true);
    try {
      var zip = input;
      if (await isSealedFile(input)) {
        if (password == null || sodium == null) {
          throw const WrongPasswordException();
        }
        zip = File(p.join(staging.path, 'plain.zip'));
        await openSealedFile(sodium, input, zip, password);
      }
      final (data, photos) = await runJob(
        _readJob(zip.path, staging.path),
        onProgress: onProgress,
        cancel: cancel,
      );
      return OpenedBundle._(data, staging, photos);
    } catch (_) {
      await staging.delete(recursive: true);
      rethrow;
    }
  }

  Future<MergeResult> preview(Store store) =>
      store.previewMerge(data.records, data.purges);

  /// Joins the bundle with the data of the app.
  Future<MergeResult> apply(
    Store store,
    PhotoFolder folder, {
    Report? onProgress,
    Cancel? cancel,
  }) => _withPhotos(
    folder,
    cancel,
    () => mergeData(store, data, onProgress: onProgress, cancel: cancel),
  );

  Future<RestoreResult> restore(
    Store store,
    PhotoFolder folder,
    RestoreMode mode, {
    Report? onProgress,
    Cancel? cancel,
  }) => _withPhotos(
    folder,
    cancel,
    () =>
        restoreData(store, data, mode, onProgress: onProgress, cancel: cancel),
  );

  /// The photos go first. If the data fails after that, they go away again.
  Future<T> _withPhotos<T>(
    PhotoFolder folder,
    Cancel? cancel,
    Future<T> Function() apply,
  ) async {
    final added = <String>[];
    try {
      for (final hash in photos) {
        cancel?.check();
        if (folder.has(hash)) continue;
        await folder.take(hash, File(p.join(_staging.path, '$hash.jpg')));
        added.add(hash);
      }
      return await apply();
    } catch (_) {
      await folder.remove(added);
      rethrow;
    }
  }

  Future<void> close() async {
    if (_staging.existsSync()) await _staging.delete(recursive: true);
  }
}

(DataFile, Set<String>) Function(Report) _readJob(
  String zipPath,
  String staging,
) => (report) {
  final input = InputFileStream(zipPath);
  try {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeStream(input, throwOnError: true);
    } on ArchiveException {
      throw const InvalidFileException('This is not a Kabinett export');
    }
    if (archive.length > _maxEntries) {
      throw const InvalidFileException('The file has too many entries');
    }
    // The photos do not compress. A photo that grows much is an attack.
    final photoLimit = File(zipPath).lengthSync() * 2 + (1 << 20);
    var photoBytes = 0;
    ArchiveFile? manifest;
    ArchiveFile? data;
    final photos = <String, ArchiveFile>{};
    final names = <String>{};
    for (final entry in archive) {
      final name = entry.name;
      if (!names.add(name)) {
        throw const InvalidFileException('A name is there two times');
      }
      if (entry.isSymbolicLink || !entry.isFile) {
        throw const InvalidFileException('The file holds a link or a folder');
      }
      if (name == 'manifest.json') {
        manifest = entry;
      } else if (name == 'data.json') {
        data = entry;
      } else if (_photoName.firstMatch(name) case final RegExpMatch match) {
        photos[match[1]!] = entry;
        photoBytes += entry.size;
        if (entry.size > maxPhotoBytes || photoBytes > photoLimit) {
          throw const InvalidFileException('The photos are too large');
        }
      } else if (!_typeName.hasMatch(name)) {
        throw InvalidFileException(
          'The file holds an entry that does not belong there',
          path: displayName(name),
        );
      }
    }
    if (manifest == null || data == null) {
      throw const InvalidFileException('This is not a Kabinett export');
    }
    final head = ObjectReader(
      decodeUntrusted(
        utf8.decode(_unpack(manifest, _maxManifest), allowMalformed: true),
        maxBytes: _maxManifest,
      ),
      'manifest',
    );
    if (head.integer('formatVersion', min: 1) > bundleFormatVersion) {
      throw const InvalidFileException(
        'A newer version of the app made this file. Update the app',
      );
    }
    report(0.05);
    final parsed = parseDataFile(
      _unpack(data, maxDataBytes),
      report: (part) => report(0.05 + part * 0.45),
    );
    var done = 0;
    final kept = <String>{};
    final wanted = parsed.photoHashes;
    for (final MapEntry(key: hash, value: entry) in photos.entries) {
      final bytes = _unpack(entry, maxPhotoBytes);
      if (sha256.convert(bytes).toString() != hash) {
        throw InvalidFileException('A photo is damaged', path: entry.name);
      }
      if (wanted.contains(hash)) {
        File(p.join(staging, '$hash.jpg')).writeAsBytesSync(bytes);
        kept.add(hash);
      }
      report(0.5 + 0.5 * ++done / photos.length);
    }
    return (parsed, kept);
  } finally {
    input.closeSync();
  }
};

/// Shows a name from an unknown file. It cannot fill the screen.
String displayName(String name) {
  final plain = name.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '?');
  return plain.length > 80 ? '${plain.substring(0, 80)}...' : plain;
}

/// Unpacks one entry, and stops when it is larger than [limit]. The size in
/// the head of a zip can be a lie.
Uint8List _unpack(ArchiveFile entry, int limit) {
  final out = _LimitedOutput(limit);
  try {
    entry.writeContent(out);
  } on InvalidFileException {
    rethrow;
  } catch (_) {
    if (out.isFull) {
      throw const InvalidFileException('The file is too large when unpacked');
    }
    throw InvalidFileException(
      'The file is damaged',
      path: displayName(entry.name),
    );
  }
  final bytes = out.take();
  final crc = entry.crc32;
  if (crc != null && getCrc32(bytes) != crc) {
    throw InvalidFileException(
      'The file is damaged',
      path: displayName(entry.name),
    );
  }
  return bytes;
}

class _LimitedOutput extends OutputMemoryStream {
  _LimitedOutput(this.limit);

  final int limit;
  bool isFull = false;

  void _room(int count) {
    if (length + count <= limit) return;
    isFull = true;
    throw const InvalidFileException('The file is too large when unpacked');
  }

  @override
  void writeByte(int value) {
    _room(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _room(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeRange(Uint8List bytes, int start, int end) {
    _room(end - start);
    super.writeRange(bytes, start, end);
  }

  @override
  void writeStream(InputStream stream) {
    _room(stream.length);
    super.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _room(count);
    super.writeBackReference(distance, count);
  }

  // The size in the head can ask for all the memory of the device.
  @override
  void reserve(int total) {
    if (total <= limit) super.reserve(total);
  }

  Uint8List take() => getBytes();
}

/// The number of items in a data file, for a list on the screen.
Map<String, int> countsOf(DataFile file) => {
  'collections': file.count(RecordKind.collection),
  'things': file.count(RecordKind.thing),
  'copies': file.count(RecordKind.copy),
};
