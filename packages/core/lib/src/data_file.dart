import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'clock.dart';
import 'database.dart';
import 'ids.dart';
import 'job.dart';
import 'reader.dart';
import 'record_codec.dart';
import 'store.dart';

const dataFormatVersion = 1;

/// The version of the records in a data file.
///
/// It is not the version of the database. An older app can read the file, as
/// long as the records stay the same.
const dataSchema = 1;
const maxDataBytes = 400 * 1024 * 1024;

/// One row of the history in a file.
typedef HistoryRow = ({
  String record,
  String kind,
  String field,
  String? before,
  String? after,
  String stamp,
  bool lost,
});

/// All that a data file holds.
class DataFile {
  DataFile({
    required this.records,
    required this.purges,
    required this.history,
    required this.made,
    required this.device,
  });

  final List<RecordPatch> records;
  final List<PurgeMark> purges;
  final List<HistoryRow> history;
  final DateTime made;
  final String device;

  int count(RecordKind kind) =>
      records.where((record) => record.kind == kind).length;

  Set<String> get photoHashes => {
    for (final record in records)
      if (record.kind == RecordKind.photo)
        if (record.fields['hash']?.value case final String hash)
          if (isPhotoHash(hash)) hash,
  };
}

/// Copies the database into [folder] in one moment. The app can continue to
/// write after this.
Future<File> snapshot(Store store, Directory folder) async {
  await folder.create(recursive: true);
  final file = File(p.join(folder.path, 'snapshot-${newId()}.sqlite'));
  await store.db.customStatement('VACUUM INTO ?', [file.path]);
  return file;
}

/// Writes the data of a snapshot as JSON, and gives the hashes of its photos.
///
/// The file has no keys and no linked devices.
Set<String> writeDataFile(
  String snapshotPath,
  void Function(List<int>) write,
  DateTime made,
  Report report,
) {
  final db = sqlite3.open(snapshotPath, mode: OpenMode.readOnly);
  final hashes = <String>{};
  final buffer = StringBuffer();
  void flush([bool all = false]) {
    if (!all && buffer.length < 1 << 16) return;
    write(utf8.encode(buffer.toString()));
    buffer.clear();
  }

  try {
    int number(String sql) => db.select(sql).first.values.first! as int;
    final total =
        number('SELECT count(*) FROM registers') +
        number('SELECT count(*) FROM changes') +
        1;
    final device = db
        .select("SELECT value FROM meta WHERE name = 'device'")
        .first['value'];
    var done = 0;
    buffer.write(
      '{"formatVersion":$dataFormatVersion,'
      '"schema":$dataSchema,'
      '"made":${jsonEncode(made.toUtc().toIso8601String())},'
      '"device":${jsonEncode(device)},\n"records":[',
    );
    final registers = db.prepare(
      'SELECT r.record_id, k.kind, r.field, r.value, r.stamp FROM registers r '
      "JOIN records k ON k.id = r.record_id WHERE k.kind != 'device' "
      'ORDER BY r.record_id, r.field',
    );
    String? open;
    for (final cursor = registers.selectCursor(); cursor.moveNext();) {
      final row = cursor.current;
      final id = row.columnAt(0) as String;
      final field = row.columnAt(2) as String;
      final value = row.columnAt(3) as String;
      if (id != open) {
        buffer.write(open == null ? '\n' : '}},\n');
        buffer.write('{"id":"$id","kind":"${row.columnAt(1)}","fields":{');
        open = id;
      } else {
        buffer.write(',');
      }
      buffer.write('${jsonEncode(field)}:[$value,"${row.columnAt(4)}"]');
      if (field == 'hash') {
        final hash = jsonDecode(value);
        if (hash is String && isPhotoHash(hash)) hashes.add(hash);
      }
      flush();
      if (++done % 1000 == 0) report(done / total);
    }
    registers.close();
    buffer.write('${open == null ? '' : '}}\n'}],\n"purges":[');
    var first = true;
    for (final row in db.select('SELECT id, stamp FROM purges ORDER BY id')) {
      buffer.write('${first ? '\n' : ',\n'}["${row['id']}","${row['stamp']}"]');
      first = false;
      flush();
    }
    buffer.write('],\n"history":[');
    final changes = db.prepare(
      'SELECT record_id, kind, field, old_value, new_value, stamp, lost '
      "FROM changes WHERE kind != 'device' ORDER BY id",
    );
    first = true;
    for (final cursor = changes.selectCursor(); cursor.moveNext();) {
      final row = cursor.current;
      buffer.write(
        '${first ? '\n' : ',\n'}["${row.columnAt(0)}","${row.columnAt(1)}",'
        '${jsonEncode(row.columnAt(2))},${row.columnAt(3) ?? 'null'},'
        '${row.columnAt(4) ?? 'null'},"${row.columnAt(5)}",'
        '${row.columnAt(6) == 1}]',
      );
      first = false;
      flush();
      if (++done % 1000 == 0) report(done / total);
    }
    changes.close();
    buffer.write(']}\n');
    flush(true);
    report(1);
  } finally {
    db.close();
  }
  return hashes;
}

/// Reads and checks a full data file. It throws at the first problem.
DataFile parseDataFile(List<int> bytes, {Report? report}) {
  if (bytes.length > maxDataBytes) {
    throw const InvalidFileException('The data file is too large');
  }
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const InvalidFileException('The data file is not correct text');
  }
  final json = decodeUntrusted(text, maxBytes: maxDataBytes, maxDepth: 24);
  final reader = ObjectReader(json, 'data');
  if (reader.integer('formatVersion', min: 1) > dataFormatVersion ||
      reader.integer('schema', min: 1) > dataSchema) {
    throw const InvalidFileException(
      'A newer version of the app made this file. Update the app',
    );
  }
  final made = DateTime.tryParse(reader.text('made', max: 40));
  if (made == null) reader.fail('made', 'This is not a time');
  final device = readId(reader.raw('device'), 'data.device');
  final records = <RecordPatch>[];
  final ids = <String>{};
  final raw = reader.list('records', max: 5000000);
  for (final (i, each) in raw.indexed) {
    final record = patchFromJson(each, 'records[$i]');
    if (!ids.add(record.id)) {
      throw InvalidFileException(
        'This record is there two times',
        path: 'records[$i]',
      );
    }
    // A device link stays on its device.
    if (record.kind != RecordKind.device) records.add(record);
    if (i % 1000 == 0) report?.call(i / raw.length);
  }
  final file = DataFile(
    records: records,
    purges: [
      for (final (i, each) in reader.list('purges', max: 5000000).indexed)
        purgeFromJson(each, 'purges[$i]'),
    ],
    history: [
      for (final (i, each) in reader.list('history', max: 20000000).indexed)
        _historyRow(each, 'history[$i]'),
    ],
    made: made,
    device: device,
  );
  reader.finish();
  return file;
}

HistoryRow _historyRow(Object? json, String path) {
  if (json is! List ||
      json.length != 7 ||
      json[1] is! String ||
      RecordKind.of(json[1] as String) == null ||
      json[2] is! String ||
      (json[2] as String).length > 100 ||
      json[6] is! bool) {
    throw InvalidFileException('A row of the history is wrong', path: path);
  }
  String? text(Object? value) => value == null ? null : jsonEncode(value);
  return (
    record: readId(json[0], path),
    kind: json[1] as String,
    field: json[2] as String,
    before: text(json[3]),
    after: text(json[4]),
    stamp: '${readStamp(json[5], path)}',
    lost: json[6] as bool,
  );
}

/// Finds the first stamp in [file] that is too far in the future.
void checkDataClock(DataFile file, HybridClock clock) {
  for (final record in file.records) {
    for (final field in record.fields.values) {
      clock.checkDrift(field.stamp);
    }
  }
}

/// The number of things and copies in a snapshot.
(int, int) countAlive(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    int count(String table) =>
        db.select('SELECT count(*) FROM $table WHERE alive').first.values.first!
            as int;
    return (count('things'), count('copies'));
  } finally {
    db.close();
  }
}

int schemaVersionOf(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    return db.userVersion;
  } finally {
    db.close();
  }
}

/// Copies a database file, together with its write-ahead log.
void copyDatabase(String from, String to) {
  final db = sqlite3.open(from);
  try {
    db.execute('VACUUM INTO ?', [to]);
  } finally {
    db.close();
  }
}
