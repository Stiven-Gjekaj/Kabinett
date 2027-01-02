import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'data_file.dart';
import 'ids.dart';
import 'job.dart';
import 'photos.dart';
import 'reader.dart';
import 'store.dart';
import 'transfer.dart';

const backupFormatVersion = 1;

/// The number of daily backups, and of backups before a risky step.
const keptBackups = 7;

/// Why the app made a backup.
enum BackupReason {
  daily,
  manual,
  beforeImport,
  beforeMerge,
  beforeTypeChange,
  beforeRestore,
  beforeSync;

  static BackupReason of(Object? name) =>
      values.firstWhere((each) => each.name == name, orElse: () => manual);
}

/// A folder for backups, inside or outside the app.
///
/// Android gives no path for a folder that the user selects, so the app has a
/// second class for it. All names are relative and use "/".
abstract interface class BackupPlace {
  /// The names of the files and folders in [folder].
  Future<List<String>> list(String folder);

  /// The length of each file in [folder], or null if the system does not know
  /// it.
  Future<Map<String, int?>> lengths(String folder);

  Future<Uint8List?> read(String name);

  /// Writes a file. It must not show a file that is not complete.
  Future<void> write(String name, Uint8List bytes);

  /// Deletes a file, or a folder with all that is in it.
  Future<void> delete(String name);
}

class FolderPlace implements BackupPlace {
  FolderPlace(this.root);

  final Directory root;

  String _path(String name) => p.joinAll([root.path, ...name.split('/')]);

  @override
  Future<List<String>> list(String folder) async {
    // If the outside folder is gone, say so. Do not show an empty list.
    if (!root.existsSync()) throw const BackupPlaceException();
    final at = Directory(folder.isEmpty ? root.path : _path(folder));
    if (!at.existsSync()) return const [];
    return [await for (final each in at.list()) p.basename(each.path)];
  }

  @override
  Future<Map<String, int?>> lengths(String folder) async => {
    for (final name in await list(folder))
      if (await File('${_path(folder)}/$name').stat() case final stat
          when stat.type == FileSystemEntityType.file)
        name: stat.size,
  };

  @override
  Future<Uint8List?> read(String name) async {
    final file = File(_path(name));
    return file.existsSync() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    if (!root.existsSync()) throw const BackupPlaceException();
    final file = File(_path(name));
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    try {
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
    } catch (_) {
      // On a full disk, a part only takes more space.
      await _tryTo(() => part.delete());
      rethrow;
    }
  }

  @override
  Future<void> delete(String name) async {
    final path = _path(name);
    if (FileSystemEntity.isDirectorySync(path)) {
      await Directory(path).delete(recursive: true);
    } else if (File(path).existsSync()) {
      await File(path).delete();
    }
  }
}

/// Cleans up after a fault. A second fault must not hide the first one.
Future<void> _tryTo(Future<void> Function() work) async {
  try {
    await work();
  } on Exception {
    return;
  }
}

/// The app cannot use the backup folder.
class BackupPlaceException implements Exception {
  const BackupPlaceException([this.message = 'The app cannot open the folder']);
  final String message;

  @override
  String toString() => message;
}

/// One backup in a place.
class BackupInfo {
  const BackupInfo({
    required this.path,
    required this.made,
    required this.reason,
    required this.device,
    required this.things,
    required this.copies,
    required this.photos,
    required this.dataHash,
  });

  /// The folder of the backup in its place.
  final String path;
  final DateTime made;
  final BackupReason reason;
  final String device;
  final int things;
  final int copies;
  final Set<String> photos;
  final String dataHash;
}

/// Makes, lists, and restores backups in one place.
///
///     Kabinett-DEVICE/backups/TIME-REASON/data.json.gz
///     Kabinett-DEVICE/backups/TIME-REASON/manifest.json    the last file
///     Kabinett-DEVICE/photos/HASH.jpg                      all backups share it
///
/// Two devices can use the same outside folder, so each one has its own part.
/// The name of the app tells a person what the folder is.
class Backups {
  Backups(this.place);

  final BackupPlace place;

  static final _folderName = RegExp(r'^\d{8}T\d{9}Z-[a-zA-Z]+$');
  static final _deviceName = RegExp(r'^Kabinett-[0-9a-f]{8}$');

  /// The time without marks, for example 20261229T193000123Z.
  static String _timeName(DateTime time) => DateTime.fromMillisecondsSinceEpoch(
    time.millisecondsSinceEpoch,
    isUtc: true,
  ).toIso8601String().replaceAll(RegExp('[-:.]'), '');

  /// Makes a backup and removes the old ones.
  ///
  /// The backup with the path [keep] stays, also if it is old. The user can be
  /// about to restore it.
  Future<BackupInfo> make(
    Store store,
    PhotoFolder photos,
    BackupReason reason, {
    required Directory work,
    String? keep,
    DateTime? now,
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final made = (now ?? DateTime.now()).toUtc();
    final device = 'Kabinett-${store.deviceId.substring(0, 8)}';
    final copy = await snapshot(store, work);
    final (Uint8List, Set<String>, int, int) built;
    try {
      built = await runJob(_packJob(copy.path, made), cancel: cancel);
    } finally {
      if (copy.existsSync()) await copy.delete();
    }
    final (data, hashes, things, copies) = built;
    final there = await place.lengths('$device/photos');
    // A photo can be gone from the app, for example after a restore without a
    // network. The folder can be the only place that still has it.
    final present = {
      for (final hash in hashes)
        if (photos.has(hash) || there.containsKey('$hash.jpg')) hash,
    };
    var done = 0;
    for (final hash in present) {
      cancel?.check();
      onProgress?.call(++done / present.length * 0.9);
      if (!photos.has(hash)) continue;
      final photo = photos.file(hash);
      final name = '$hash.jpg';
      // A cloud folder can make a file empty or cut it.
      if (!there.containsKey(name) ||
          there[name] != null && there[name] != await photo.length()) {
        await place.write('$device/photos/$name', await photo.readAsBytes());
      }
    }
    final folder = '$device/backups/${_timeName(made)}-${reason.name}';
    final info = BackupInfo(
      path: folder,
      made: made,
      reason: reason,
      device: device,
      things: things,
      copies: copies,
      photos: present,
      dataHash: '${sha256.convert(data)}',
    );
    try {
      await place.write('$folder/data.json.gz', data);
      // A backup without this file is not complete, and the list leaves it out.
      await place.write(
        '$folder/manifest.json',
        utf8.encode(
          jsonEncode({
            'app': 'Kabinett',
            'formatVersion': backupFormatVersion,
            'made': made.toIso8601String(),
            'reason': reason.name,
            'things': things,
            'copies': copies,
            'dataHash': info.dataHash,
            'photos': present.toList()..sort(),
          }),
        ),
      );
    } catch (_) {
      await _tryTo(() => place.delete(folder));
      rethrow;
    }
    await _clean(device, {folder, ?keep});
    onProgress?.call(1);
    return info;
  }

  static (Uint8List, Set<String>, int, int) Function(Report) _packJob(
    String snapshotPath,
    DateTime made,
  ) => (report) {
    final out = BytesBuilder(copy: false);
    final gzip = GZipCodec(level: 6).encoder
        .startChunkedConversion(ByteConversionSink.withCallback(out.add));
    final hashes = writeDataFile(snapshotPath, gzip.add, made, report);
    gzip.close();
    final counts = countAlive(snapshotPath);
    return (out.takeBytes(), hashes, counts.$1, counts.$2);
  };

  /// All complete backups, the newest one first.
  Future<List<BackupInfo>> list() async {
    final out = <BackupInfo>[];
    final closed = <String, Exception>{};
    for (final device in await place.list('')) {
      if (_deviceName.hasMatch(device)) {
        out.addAll(await _listOf(device, closed));
      }
    }
    if (out.isEmpty && closed.isNotEmpty) throw closed.values.first;
    return out..sort((a, b) => b.made.compareTo(a.made));
  }

  /// A backup that does not open now goes into [closed]. It can be in a cloud
  /// folder while the device is offline.
  Future<List<BackupInfo>> _listOf(
    String device,
    Map<String, Exception> closed,
  ) async {
    final out = <BackupInfo>[];
    for (final name in await place.list('$device/backups')) {
      if (!_folderName.hasMatch(name)) continue;
      final path = '$device/backups/$name';
      final Uint8List? bytes;
      try {
        bytes = await place.read('$path/manifest.json');
      } on FileSystemException catch (error) {
        closed[path] = error;
        continue;
      } on BackupPlaceException catch (error) {
        closed[path] = error;
        continue;
      }
      if (bytes == null) continue;
      try {
        final json = ObjectReader(
          decodeUntrusted(utf8.decode(bytes), maxBytes: 64 * 1024 * 1024),
          '',
        );
        out.add(
          BackupInfo(
            path: path,
            made: DateTime.parse(json.text('made')),
            reason: BackupReason.of(json.raw('reason')),
            device: device,
            things: json.integer('things'),
            copies: json.integer('copies'),
            photos: {
              for (final hash in json.list('photos', max: 5000000))
                if (hash is String && isPhotoHash(hash)) hash,
            },
            dataHash: json.text('dataHash'),
          ),
        );
      } on InvalidFileException {
        continue;
      } on FormatException {
        continue;
      }
    }
    return out..sort((a, b) => b.made.compareTo(a.made));
  }

  /// Removes the old backups. A backup with a path in [keep] stays.
  ///
  /// The new backup must be one of them. If the clock was wrong before, its time
  /// can be older than the time of the others.
  Future<void> _clean(String device, Set<String> keep) async {
    final closed = <String, Exception>{};
    final complete = await _listOf(device, closed);
    bool isDaily(BackupInfo each) => each.reason == BackupReason.daily;
    final kept = {
      ...complete.where(isDaily).take(keptBackups),
      ...complete.where((each) => !isDaily(each)).take(keptBackups),
      ...complete.where((each) => keep.contains(each.path)),
    };
    final keptPaths = {for (final each in kept) each.path, ...closed.keys};
    for (final name in await place.list('$device/backups')) {
      final path = '$device/backups/$name';
      if (_folderName.hasMatch(name) && !keptPaths.contains(path)) {
        // A stop in the middle must not leave a backup that looks complete.
        await place.delete('$path/manifest.json');
        await place.delete(path);
      }
    }
    // Nobody knows which photos such a backup needs.
    if (closed.isNotEmpty) return;
    final used = {for (final each in kept) ...each.photos};
    for (final name in await place.list('$device/photos')) {
      if (!used.contains(p.basenameWithoutExtension(name))) {
        await place.delete('$device/photos/$name');
      }
    }
  }

  /// Reads and checks a backup. It changes nothing.
  Future<DataFile> open(BackupInfo info) async {
    final bytes = await place.read('${info.path}/data.json.gz');
    if (bytes == null || '${sha256.convert(bytes)}' != info.dataHash) {
      throw const InvalidFileException('The backup is damaged');
    }
    return runJob(_openJob(bytes));
  }

  static DataFile Function(Report) _openJob(Uint8List bytes) =>
      (report) => parseDataFile(_gunzip(bytes), report: report);

  /// Restores a backup. Gives the result and the number of missing photos.
  Future<(RestoreResult, int)> restore(
    BackupInfo info,
    Store store,
    PhotoFolder photos,
    RestoreMode mode, {
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final data = await open(info);
    final result = await restoreData(
      store,
      data,
      mode,
      onProgress: (part) => onProgress?.call(part / 2),
      cancel: cancel,
    );
    // The data is safe now. A damaged photo must not stop the restore.
    var missing = 0;
    var done = 0;
    final hashes = data.photoHashes;
    for (final hash in hashes) {
      onProgress?.call(0.5 + 0.5 * ++done / hashes.length);
      if (photos.has(hash)) continue;
      final bytes = await _readPhoto('${info.device}/photos/$hash.jpg');
      try {
        if (bytes == null) throw const InvalidFileException('');
        await photos.addExact(hash, bytes);
      } on InvalidFileException {
        missing++;
      }
    }
    await photos.removeUnused(store);
    return (result, missing);
  }

  /// Gives null if the photo does not open. A file in a cloud folder does not
  /// open while the device is offline.
  Future<Uint8List?> _readPhoto(String name) async {
    try {
      return await place.read(name);
    } on FileSystemException {
      return null;
    } on BackupPlaceException {
      return null;
    }
  }
}

Uint8List _gunzip(Uint8List bytes) {
  final out = BytesBuilder(copy: false);
  final sink = gzip.decoder.startChunkedConversion(
    _LimitSink(out, maxDataBytes),
  );
  try {
    const step = 1 << 16;
    for (var at = 0; at < bytes.length; at += step) {
      final end = at + step < bytes.length ? at + step : bytes.length;
      sink.add(Uint8List.sublistView(bytes, at, end));
    }
    sink.close();
  } on FormatException {
    throw const InvalidFileException('The backup is damaged');
  }
  return out.takeBytes();
}

class _LimitSink implements Sink<List<int>> {
  _LimitSink(this.out, this.limit);

  final BytesBuilder out;
  final int limit;

  @override
  void add(List<int> data) {
    if (out.length + data.length > limit) {
      throw const InvalidFileException('The file is too large when unpacked');
    }
    out.add(data);
  }

  @override
  void close() {}
}

/// Copies the database file before a migration. Gives null if there is none.
///
/// [version] is the schema version of the app. If a start stops before the end
/// of the migration, the next start makes a new copy. Only the last one stays,
/// so that the copies do not fill the disk.
Future<File?> copyBeforeMigration(
  File database,
  Directory folder,
  int version,
) async {
  if (!database.existsSync()) return null;
  final before = schemaVersionOf(database.path);
  if (before == 0 || before >= version) return null;
  await folder.create(recursive: true);
  final part = File(p.join(folder.path, 'new.sqlite'));
  Future<void> removePart() async {
    for (final each in [part, File('${part.path}-journal')]) {
      if (each.existsSync()) await _tryTo(() => each.delete());
    }
  }

  await removePart();
  try {
    copyDatabase(database.path, part.path);
  } catch (_) {
    await removePart();
    rethrow;
  }
  final old = [
    for (final each in folder.listSync().whereType<File>())
      if (_copyName.firstMatch(p.basename(each.path))?[1] == '$before') each,
  ];
  final to = await part.rename(
    p.join(folder.path, 'version-$before-${newId()}.sqlite'),
  );
  for (final each in old) {
    await _tryTo(() => each.delete());
  }
  return to;
}

/// Deletes the copies of [copyBeforeMigration] that are older than 30 days.
///
/// A copy holds items that the user erased after the update, so it must not
/// stay for good.
Future<void> removeOldCopies(Directory folder, DateTime now) async {
  if (!folder.existsSync()) return;
  final limit = now.subtract(const Duration(days: 30));
  for (final each in folder.listSync().whereType<File>()) {
    if (!_copyName.hasMatch(p.basename(each.path))) continue;
    if (each.lastModifiedSync().isAfter(limit)) continue;
    await _tryTo(() => each.delete());
  }
}

final _copyName = RegExp(r'^version-(\d+)-[0-9a-f-]{36}\.sqlite$');
