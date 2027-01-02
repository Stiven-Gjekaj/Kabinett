import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import 'data_file.dart';
import 'database.dart';
import 'ids.dart';
import 'job.dart';
import 'store.dart';

/// Tells if the app holds no data yet.
Future<bool> isEmptyStore(Store store) async =>
    (await store.db
            .customSelect(
              "SELECT 1 FROM records WHERE kind != 'device' "
              'UNION ALL SELECT 1 FROM purges LIMIT 1',
            )
            .get())
        .isEmpty;

/// Joins a data file with the data of the app, with the rules of the sync.
///
/// An import into an empty app and a merge from a file are the same. All goes
/// into one transaction, so a failure changes nothing.
Future<MergeResult> mergeData(
  Store store,
  DataFile file, {
  Report? onProgress,
  Cancel? cancel,
}) => store.merge(
  file.records,
  file.purges,
  inTransaction: () => _addHistory(store, file.history),
  onProgress: onProgress,
  cancel: cancel,
);

Future<void> _addHistory(Store store, List<HistoryRow> history) async {
  final db = store.db;
  // The history of a file is more complete than the rows that the merge made,
  // but a row can be there already. Parts keep the screen free.
  for (final part in history.slices(1000)) {
    await db.batch((batch) {
      batch.insertAll(db.changes, [
        for (final row in part)
          ChangesCompanion.insert(
            recordId: row.record,
            kind: row.kind,
            field: row.field,
            oldValue: Value(row.before),
            newValue: Value(row.after),
            stamp: row.stamp,
            lost: Value(row.lost),
          ),
      ], mode: InsertMode.insertOrReplace);
    });
  }
  await db.batch((batch) {
    // The merge and the file can each have a row for the first save of a
    // record. The earliest one is correct.
    batch.customStatement(
      "DELETE FROM changes WHERE field = '*' AND EXISTS("
      'SELECT 1 FROM changes b WHERE b.record_id = changes.record_id '
      "AND b.field = '*' AND b.stamp < changes.stamp)",
    );
    // An erased item must not come back through its history.
    batch.customStatement(
      'DELETE FROM changes WHERE record_id IN (SELECT id FROM purges)',
    );
    batch.customStatement(
      "DELETE FROM changes WHERE substr(field, 1, 4) = 'tag:' "
      'AND substr(field, 5) IN (SELECT id FROM purges)',
    );
  });
}

/// How a restore treats the data that the app has now.
enum RestoreMode {
  /// Adds what is gone. It does not change an item that is still there.
  bringBack,

  /// Makes the app the same as the backup, on each linked device.
  match,
}

class RestoreResult {
  int broughtBack = 0;
  int changed = 0;
  int trashed = 0;

  bool get isEmpty => broughtBack + changed + trashed == 0;
}

/// Restores a backup into an app that holds data.
///
/// Each change is a new edit of the user. In this way the choice of the user
/// wins on each linked device, and not the age of the data.
Future<RestoreResult> restoreData(
  Store store,
  DataFile file,
  RestoreMode mode, {
  Report? onProgress,
  Cancel? cancel,
}) async {
  final result = RestoreResult();
  if (await isEmptyStore(store)) {
    result.broughtBack = (await mergeData(
      store,
      file,
      onProgress: onProgress,
      cancel: cancel,
    )).added;
    return result;
  }
  final db = store.db;
  final backup = {for (final record in file.records) record.id: record};

  bool aliveInBackup(RecordPatch record) {
    RecordPatch? at = record;
    final seen = <String>{};
    while (at != null) {
      if (!seen.add(at.id) || !_isAlive(at)) return false;
      final owner = at.fields['owner']?.value;
      if (owner == null) return true;
      at = backup[owner];
    }
    return false;
  }

  await db.transaction(() async {
    final erased = {
      for (final row in await db.select(db.purges).get()) row.id: row.stamp,
    };
    final now = {
      for (final row in await db.select(db.records).get()) row.id: row,
    };

    // An erased id never comes back. A restored item gets a new id, and two
    // devices that restore the same backup get the same one.
    final renamed = <String, String>{};
    for (final id in backup.keys) {
      if (!erased.containsKey(id)) continue;
      var fresh = id;
      while (erased.containsKey(fresh)) {
        fresh = derivedId([fresh, 'restore', erased[fresh]!]);
      }
      renamed[id] = fresh;
    }
    String newName(String id) => renamed[id] ?? id;
    Object? translate(String field, Object? value) => switch (field) {
      'owner' ||
      'thing' ||
      'parent' ||
      'location' ||
      'type' when value is String => newName(value),
      // A saved view holds the id of its tag.
      'definition' when value is Map<String, Object?> => {
        ...value,
        if (value['tag'] case final String tag) 'tag': newName(tag),
      },
      _ => value,
    };
    String translateField(String field) =>
        field.startsWith('tag:') ? 'tag:${newName(field.substring(4))}' : field;

    final edits = <Edit>[];
    final current = await _readAll(store);
    for (final record in file.records) {
      final alive = aliveInBackup(record);
      final id = newName(record.id);
      final present = now[id];
      final wasHere = present != null && _aliveNow(present, now);
      if (mode == RestoreMode.bringBack) {
        if (!alive) continue;
        if (wasHere) {
          // The item stayed, but a link of it can point at an erased item.
          final fields = <String, Object?>{};
          for (final MapEntry(:key, :value) in record.fields.entries) {
            final link = value.value;
            final isLost =
                const ['thing', 'parent', 'location'].contains(key) &&
                link is String &&
                renamed.containsKey(link);
            final held = current[id]?[key];
            if (isLost && (held == null || held == link)) {
              fields[key] = renamed[link];
            }
            if (record.kind == RecordKind.view && key == 'definition') {
              final now = translate(key, held);
              if (!_same(held, now)) fields[key] = now;
            }
            if (key.startsWith('tag:') &&
                value.value == true &&
                renamed.containsKey(key.substring(4))) {
              fields[translateField(key)] = true;
            }
          }
          if (fields.isNotEmpty) edits.add(Edit(record.kind, id, fields));
          continue;
        }
        if (present != null) {
          // It is in the trash. The newest values are there with it.
          if (!present.alive) edits.add(Edit.restore(record.kind, id));
          result.broughtBack++;
          continue;
        }
      }
      final held = current[id] ?? const <String, Object?>{};
      final fields = <String, Object?>{};
      for (final MapEntry(:key, :value) in record.fields.entries) {
        if (key == touchedField || key == deletedField) continue;
        fields[translateField(key)] = translate(key, value.value);
      }
      if (mode == RestoreMode.match) {
        for (final key in held.keys) {
          if (key == touchedField || key == deletedField) continue;
          if (held[key] != null) fields.putIfAbsent(key, () => null);
        }
        fields.removeWhere((key, value) => _same(held[key], value));
      }
      final isDeleted = !_isAlive(record);
      if (present == null) {
        if (isDeleted) fields[deletedField] = true;
      } else if (present.alive == isDeleted) {
        fields[deletedField] = isDeleted;
      }
      if (fields.isEmpty) continue;
      edits.add(Edit(record.kind, id, fields));
      present == null || (!wasHere && alive)
          ? result.broughtBack++
          : result.changed++;
    }
    if (mode == RestoreMode.match) {
      final kept = {for (final id in backup.keys) newName(id)};
      for (final row in now.values) {
        final kind = RecordKind.of(row.kind);
        if (kind == null || kind == RecordKind.device) continue;
        if (kept.contains(row.id) || !row.alive) continue;
        edits.add(Edit.delete(kind, row.id));
        result.trashed++;
      }
    }
    // An edit inside a deleted item brings that item back, so delete it again.
    if (mode == RestoreMode.match && edits.isNotEmpty) {
      for (final record in file.records) {
        if (!_isAlive(record)) {
          edits.add(Edit.delete(record.kind, newName(record.id)));
        }
      }
    }
    // Two parts, so that each delete is later than an edit inside the item.
    await store.write(
      [
        for (final edit in edits)
          if (edit.fields[deletedField] != true) edit,
      ],
      onProgress: onProgress,
      cancel: cancel,
    );
    await store.write([
      for (final edit in edits)
        if (edit.fields[deletedField] == true) edit,
    ], cancel: cancel);
  });
  return result;
}

bool _isAlive(RecordPatch record) {
  final deleted = record.fields[deletedField];
  if (deleted == null || deleted.value != true) return true;
  return record.fields.entries.any(
    (field) => field.key != deletedField && field.value.stamp > deleted.stamp,
  );
}

bool _aliveNow(RecordRow row, Map<String, RecordRow> all) {
  RecordRow? at = row;
  final seen = <String>{};
  while (at != null) {
    if (!at.alive || !seen.add(at.id)) return false;
    if (at.owner == null) return true;
    at = all[at.owner];
  }
  return false;
}

Future<Map<String, Map<String, Object?>>> _readAll(Store store) async {
  final all = await store.readSince(0, limit: 1 << 40);
  return {
    for (final patch in all.patches)
      patch.id: {
        for (final field in patch.fields.entries) field.key: field.value.value,
      },
  };
}

bool _same(Object? a, Object? b) {
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_same(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    return a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _same(a[key], b[key]));
  }
  return a == b;
}
