import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import 'clock.dart';
import 'database.dart';
import 'field.dart';
import 'ids.dart';
import 'job.dart';
import 'lookup_def.dart';
import 'reader.dart';
import 'record_codec.dart';
import 'text.dart';
import 'type_def.dart';

/// The field that marks a record as deleted.
const deletedField = '_deleted';

/// The field that says when something inside the record changed. An edit of a
/// copy keeps the thing alive, also if a different device deleted the thing.
const touchedField = '_touched';

/// The number of records that one part of a merge holds.
const _partSize = 500;

/// The value of a field, with the time of its last change.
typedef Stamped = ({Object? value, Stamp stamp});

/// The fields of one record that go into a merge.
class RecordPatch {
  RecordPatch(this.id, this.kind, this.fields);

  final String id;
  final RecordKind kind;
  final Map<String, Stamped> fields;
}

/// A deletion marker.
class PurgeMark {
  const PurgeMark(this.id, this.stamp);

  final String id;
  final Stamp stamp;
}

/// An edit on this device.
class Edit {
  Edit(this.kind, this.id, this.fields);

  /// Moves a record to the trash.
  Edit.delete(this.kind, this.id) : fields = {deletedField: true};

  /// Brings a record back from the trash.
  Edit.restore(this.kind, this.id) : fields = {deletedField: false};

  final RecordKind kind;
  final String id;
  final Map<String, Object?> fields;
}

/// What a merge changed, or what it would change.
class MergeResult {
  int added = 0;
  int changed = 0;
  int deleted = 0;
  int restored = 0;
  int erased = 0;

  /// Values where the two sides differ and the older one lost.
  int conflicts = 0;

  /// The titles of the first records of each group, for the preview.
  final Map<String, List<String>> examples = {};

  bool get isEmpty =>
      added + changed + deleted + restored + erased + conflicts == 0;

  void _example(String group, String text) {
    final list = examples[group] ??= [];
    if (text.isNotEmpty && list.length < 20) list.add(text);
  }
}

/// The kinds of a message to the user after a merge.
enum NoticeKind { keptEdited, erasedElsewhere, locationLoop }

class _State {
  _State(this.id, this.kind);

  final String id;
  RecordKind kind;
  final fields = <String, Stamped>{};

  Object? operator [](String field) => fields[field]?.value;

  String? text(String field) {
    final value = fields[field]?.value;
    return value is String ? value : null;
  }

  int? integer(String field) {
    final value = fields[field]?.value;
    return value is int ? value : null;
  }

  double? real(String field) {
    final value = fields[field]?.value;
    return value is num && value.isFinite ? value.toDouble() : null;
  }

  String? get owner => text('owner');

  /// A later edit wins against a delete.
  bool get alive {
    final deleted = fields[deletedField];
    if (deleted == null || deleted.value != true) return true;
    for (final entry in fields.entries) {
      if (entry.key != deletedField && entry.value.stamp > deleted.stamp) {
        return true;
      }
    }
    return false;
  }

  int get createdAt {
    final made = integer('created');
    if (made != null) return made;
    var first = 1 << 52;
    for (final field in fields.values) {
      if (field.stamp.millis < first) first = field.stamp.millis;
    }
    return first;
  }

  int get updatedAt {
    var last = 0;
    for (final field in fields.values) {
      if (field.stamp.millis > last) last = field.stamp.millis;
    }
    return last;
  }

  /// The field values in the order of their keys, so that each device writes
  /// the same text.
  Map<String, Object?> get values => {
    for (final key in fields.keys.toList()..sort())
      if (key.startsWith('v:') && fields[key]!.value != null)
        key.substring(2): fields[key]!.value,
  };

  String get label =>
      text('name') ?? text('label') ?? text('borrower') ?? kind.name;
}

/// The one path for each write: an edit, a sync, a merge, and an import.
class Store {
  Store._(this.db, this.clock, this.databaseId, this._seq);

  /// Opens the store. The first start gives the device its id.
  static Future<Store> open(
    KabinettDatabase db, {
    DateTime Function()? wall,
  }) async {
    final rows = await db.select(db.meta).get();
    final meta = {for (final row in rows) row.name: row.value};
    var device = meta['device'];
    var database = meta['database'];
    if (device == null || database == null) {
      device = newId();
      database = newId();
      await db.batch((batch) {
        batch.insertAll(db.meta, [
          MetaCompanion.insert(name: 'device', value: device!),
          MetaCompanion.insert(name: 'database', value: database!),
        ]);
      });
    }
    final last = meta['stamp'];
    return Store._(
      db,
      HybridClock(
        device,
        last: last == null ? null : Stamp.parse(last),
        wall: wall,
      ),
      database,
      int.parse(meta['seq'] ?? '0'),
    );
  }

  final KabinettDatabase db;
  final HybridClock clock;

  /// Changes when the app gets a new database, so that a linked device sends
  /// all of its data again.
  final String databaseId;
  int _seq;

  String get deviceId => clock.device;

  /// The number of the last row that this device learned.
  int get lastSeq => _seq;

  final _written = StreamController<void>.broadcast();

  /// Fires after each write that changed something.
  Stream<void> get onWrite => _written.stream;

  Future<void> close() async {
    await _written.close();
    await db.close();
  }

  // -------------------------------------------------------------------------
  // Local edits
  // -------------------------------------------------------------------------

  /// Saves edits of the user in one transaction, together with their history.
  Future<void> write(
    Iterable<Edit> edits, {
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final list = edits.toList();
    if (list.isEmpty) return;
    await _change(() async {
      final stamp = clock.next();
      final patches = <String, RecordPatch>{};
      final touch = <String>{};
      for (final edit in list) {
        final patch = patches[edit.id] ??= RecordPatch(edit.id, edit.kind, {});
        if (patch.kind != edit.kind) {
          throw StateError('A record cannot change its kind');
        }
        for (final field in edit.fields.entries) {
          // A value that no backup can give back must not come in.
          checkValue(field.value, '');
          patch.fields[field.key] = (value: field.value, stamp: stamp);
        }
        if (edit.fields[deletedField] != true) touch.add(edit.id);
      }
      await _touchOwners(patches, touch, stamp);
      await _mergeAll(
        patches.values,
        const [],
        origin: null,
        local: true,
        onProgress: onProgress,
        cancel: cancel,
      );
    });
  }

  Future<void> _touchOwners(
    Map<String, RecordPatch> patches,
    Set<String> ids,
    Stamp stamp,
  ) async {
    final seen = {...ids};
    var open = ids;
    while (open.isNotEmpty) {
      final owners = <String>{};
      final unknown = <String>[];
      for (final id in open) {
        final owner = patches[id]?.fields['owner']?.value;
        owner is String ? owners.add(owner) : unknown.add(id);
      }
      for (final row in await _recordRows(unknown)) {
        if (row.owner != null) owners.add(row.owner!);
      }
      owners.removeWhere((id) => !seen.add(id));
      final rows = await _recordRows(owners);
      for (final row in rows) {
        final kind = RecordKind.of(row.kind);
        if (kind == null) continue;
        final patch = patches[row.id] ??= RecordPatch(row.id, kind, {});
        patch.fields.putIfAbsent(
          touchedField,
          () => (value: null, stamp: stamp),
        );
      }
      open = owners;
    }
  }

  /// Erases records and all that belongs to them. This is final.
  ///
  /// Gives the hashes of the photos that nothing uses after this.
  Future<Set<String>> purge(Iterable<String> ids) async {
    final marks = [for (final id in ids) PurgeMark(id, clock.next())];
    var orphans = <String>{};
    await _change(() async {
      orphans = await _merge(const [], marks, origin: null, local: true);
    });
    await _forgetFreePages();
    return orphans;
  }

  /// Removes the erased text from the write-ahead log of SQLite.
  Future<void> _forgetFreePages() =>
      db.customSelect('PRAGMA wal_checkpoint(TRUNCATE)').get();

  // -------------------------------------------------------------------------
  // Merge
  // -------------------------------------------------------------------------

  /// Joins records from a linked device or from a file.
  ///
  /// The result is the same in each order of arrival. The same records two
  /// times have no effect.
  Future<MergeResult> merge(
    Iterable<RecordPatch> patches,
    Iterable<PurgeMark> purges, {
    String? origin,
    bool checkClock = true,
    Future<void> Function()? inTransaction,
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final result = MergeResult();
    final list = patches.toList();
    final marks = purges.toList();
    if (checkClock) {
      for (final patch in list) {
        for (final field in patch.fields.values) {
          clock.checkDrift(field.stamp);
        }
      }
      for (final mark in marks) {
        clock.checkDrift(mark.stamp);
      }
    }
    await _change(() async {
      for (final patch in list) {
        for (final field in patch.fields.values) {
          clock.see(field.stamp);
        }
      }
      for (final mark in marks) {
        clock.see(mark.stamp);
      }
      await _mergeAll(
        list,
        marks,
        origin: origin,
        local: false,
        result: result,
        onProgress: onProgress,
        cancel: cancel,
      );
      await inTransaction?.call();
      cancel?.check();
    });
    if (marks.isNotEmpty) await _forgetFreePages();
    return result;
  }

  /// Tells what [merge] would do, and changes nothing.
  Future<MergeResult> previewMerge(
    Iterable<RecordPatch> patches,
    Iterable<PurgeMark> purges,
  ) async {
    final result = MergeResult();
    Stamp? last;
    var seq = 0;
    try {
      // A write can wait before this one. Look at the clock after it.
      await db.transaction(() async {
        last = clock.last;
        seq = _seq;
        await _mergeAll(
          patches,
          purges,
          origin: null,
          local: false,
          result: result,
        );
        throw const _Undo();
      });
    } on _Undo {
      // The transaction removed all writes.
    } finally {
      if (last case final Stamp before) {
        clock.reset(before);
        _seq = seq;
      }
    }
    return result;
  }

  Future<void> _change(Future<void> Function() body) async {
    await db.transaction(() async {
      // Only one transaction runs at a time, so nothing else moves these two.
      final last = clock.last;
      final seq = _seq;
      try {
        await body();
        await db.batch((batch) {
          batch.insertAll(db.meta, [
            MetaCompanion.insert(name: 'stamp', value: '${clock.last}'),
            MetaCompanion.insert(name: 'seq', value: '$_seq'),
          ], mode: InsertMode.insertOrReplace);
        });
      } catch (_) {
        clock.reset(last);
        _seq = seq;
        rethrow;
      }
    });
    if (!_written.isClosed) _written.add(null);
  }

  Future<List<RecordRow>> _recordRows(Iterable<String> ids) async {
    if (ids.isEmpty) return const [];
    return db
        .customSelect(
          'SELECT * FROM records WHERE id IN (SELECT value FROM json_each(?))',
          variables: [Variable(jsonEncode(ids.toList()))],
        )
        .map((row) => db.records.map(row.data))
        .get();
  }

  Future<Map<String, _State>> _load(Iterable<String> ids) async {
    final states = <String, _State>{
      for (final row in await _recordRows(ids))
        if (RecordKind.of(row.kind) case final RecordKind kind)
          row.id: _State(row.id, kind),
    };
    if (states.isEmpty) return states;
    final rows = await db
        .customSelect(
          'SELECT record_id, field, value, stamp FROM registers '
          'WHERE record_id IN (SELECT value FROM json_each(?))',
          variables: [Variable(jsonEncode(states.keys.toList()))],
        )
        .get();
    for (final row in rows) {
      states[row.read<String>('record_id')]?.fields[row.read<String>(
        'field',
      )] = (
        value: jsonDecode(row.read<String>('value')),
        stamp: Stamp.parse(row.read<String>('stamp')),
      );
    }
    return states;
  }

  /// Merges in parts, so that a large file does not stop the screen.
  ///
  /// The caller has one transaction around all parts.
  Future<void> _mergeAll(
    Iterable<RecordPatch> incoming,
    Iterable<PurgeMark> marks, {
    required String? origin,
    required bool local,
    MergeResult? result,
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final patches = incoming.toList();
    if (patches.length > _partSize) {
      // A type comes before its items, and an item before its copies. Then the
      // app does not write a row two times.
      patches.sort((a, b) => a.kind.index - b.kind.index);
    }
    var first = true;
    var done = 0;
    for (final part in patches.slices(_partSize).followedBy([
      if (patches.isEmpty) const <RecordPatch>[],
    ])) {
      await _merge(
        part,
        first ? marks : const [],
        origin: origin,
        local: local,
        result: result,
      );
      first = false;
      done += part.length;
      onProgress?.call(patches.isEmpty ? 1 : done / patches.length);
      cancel?.check();
    }
  }

  Future<Set<String>> _merge(
    Iterable<RecordPatch> incoming,
    Iterable<PurgeMark> marks, {
    required String? origin,
    required bool local,
    MergeResult? result,
  }) async {
    final patches = incoming.toList();
    final orphans = await _applyPurges(marks, origin, local, result);

    // A record under an erased record is erased too.
    final linkIds = <String>{
      for (final patch in patches) ...{
        patch.id,
        if (patch.fields['owner']?.value case final String owner) owner,
      },
    };
    final gone = {
      for (final row
          in await db
              .customSelect(
                'SELECT id, stamp FROM purges '
                'WHERE id IN (SELECT value FROM json_each(?))',
                variables: [Variable(jsonEncode(linkIds.toList()))],
              )
              .get())
        row.read<String>('id'): Stamp.parse(row.read<String>('stamp')),
    };
    if (gone.isNotEmpty) {
      final late = <PurgeMark>[];
      var grew = true;
      while (grew) {
        grew = false;
        for (final patch in patches) {
          final owner = patch.fields['owner']?.value;
          if (gone.containsKey(patch.id) || !gone.containsKey(owner)) continue;
          gone[patch.id] = gone[owner]!;
          late.add(PurgeMark(patch.id, gone[owner]!));
          grew = true;
        }
      }
      orphans.addAll(await _applyPurges(late, null, local, null));
      for (final patch in patches) {
        final purge = gone[patch.id];
        if (purge == null || local || patch.kind == RecordKind.device) continue;
        if (patch.fields.values.any((field) => field.stamp > purge)) {
          await _notice(NoticeKind.erasedElsewhere, patch.id, patch.kind.name);
        }
      }
      patches.removeWhere(
        (patch) =>
            gone.containsKey(patch.id) && patch.kind != RecordKind.device,
      );
    }

    final states = await _load({for (final patch in patches) patch.id});
    final registers = <RegistersCompanion>[];
    final changes = <ChangesCompanion>[];
    final touchedKinds = <RecordKind, Set<String>>{};
    final labels = <String, (String group, String id)>{};

    for (final patch in patches) {
      final known = states[patch.id];
      if (known != null && known.kind != patch.kind) {
        throw InvalidFileException(
          'The record ${patch.id} has two different kinds',
        );
      }
      final state = known ?? _State(patch.id, patch.kind);
      states[patch.id] = state;
      final isNew = state.fields.isEmpty;
      final wasAlive = state.alive;
      final firstValues = <String, Object?>{};
      Stamp? firstStamp;
      var wrote = false;
      var changed = false;

      for (final MapEntry(key: field, value: next) in patch.fields.entries) {
        final old = state.fields[field];
        final order = old == null ? 1 : next.stamp.compareTo(old.stamp);
        if (order == 0) continue;
        final same =
            old != null && jsonEncode(old.value) == jsonEncode(next.value);
        final quiet = field == touchedField;
        if (order < 0) {
          if (same || quiet) continue;
          result?.conflicts++;
          changes.add(
            _changeRow(patch, field, null, next.value, next.stamp, lost: true),
          );
          continue;
        }
        if (local && same && !quiet && field != deletedField) continue;
        state.fields[field] = next;
        registers.add(
          RegistersCompanion.insert(
            recordId: patch.id,
            field: field,
            value: jsonEncode(next.value),
            stamp: '${next.stamp}',
            seq: ++_seq,
            origin: Value(origin),
          ),
        );
        wrote = true;
        if (quiet || same) continue;
        changed = true;
        if (isNew) {
          if (next.value != null) firstValues[field] = next.value;
          if (firstStamp == null || next.stamp > firstStamp) {
            firstStamp = next.stamp;
          }
        } else {
          changes.add(
            _changeRow(patch, field, old?.value, next.value, next.stamp),
          );
        }
      }
      if (!wrote) {
        if (isNew) states.remove(patch.id);
        continue;
      }
      if (isNew && firstStamp != null) {
        changes.add(_changeRow(patch, '*', null, firstValues, firstStamp));
      }
      (touchedKinds[state.kind] ??= {}).add(state.id);

      final group = isNew
          ? 'added'
          : wasAlive && !state.alive
          ? 'deleted'
          : !wasAlive && state.alive
          ? 'restored'
          : changed
          ? 'changed'
          : null;
      if (group != null) labels[state.id] = (group, state.id);
      if (!local && !isNew) {
        final deletion = state.fields[deletedField];
        final incomingDelete = patch.fields[deletedField];
        final edited = state.alive && deletion?.value == true;
        if (edited && (!wasAlive || incomingDelete == deletion)) {
          await _notice(NoticeKind.keptEdited, state.id, state.label);
        }
      }
    }

    await db.batch((batch) {
      batch.insertAll(
        db.registers,
        registers,
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(db.changes, changes, mode: InsertMode.insertOrIgnore);
      for (final ids in touchedKinds.values) {
        for (final id in ids) {
          final state = states[id]!;
          batch.insert(
            db.records,
            RecordsCompanion.insert(
              id: id,
              kind: state.kind.name,
              owner: Value(state.owner),
              alive: state.alive,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
    await _project(touchedKinds, states);

    if (result != null) {
      for (final (group, id) in labels.values) {
        final state = states[id]!;
        switch (group) {
          case 'added':
            result.added++;
          case 'deleted':
            result.deleted++;
          case 'restored':
            result.restored++;
          default:
            result.changed++;
        }
        if (state.kind == RecordKind.thing) {
          final row = await (db.select(
            db.things,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
          result._example(group, row?.title ?? '');
        }
      }
    }
    return orphans;
  }

  ChangesCompanion _changeRow(
    RecordPatch patch,
    String field,
    Object? before,
    Object? after,
    Stamp stamp, {
    bool lost = false,
  }) => ChangesCompanion.insert(
    recordId: patch.id,
    kind: patch.kind.name,
    field: field,
    oldValue: Value(before == null ? null : jsonEncode(before)),
    newValue: Value(after == null ? null : jsonEncode(after)),
    stamp: '$stamp',
    lost: Value(lost),
  );

  Future<void> _notice(NoticeKind kind, String? id, String detail) async {
    await db
        .into(db.notices)
        .insert(
          NoticesCompanion.insert(
            kind: kind.name,
            recordId: Value(id),
            detail: detail,
            at: clock.wallMillis,
          ),
        );
  }

  Future<Set<String>> _applyPurges(
    Iterable<PurgeMark> marks,
    String? origin,
    bool local,
    MergeResult? result,
  ) async {
    final wanted = <String, Stamp>{};
    for (final mark in marks) {
      final old = wanted[mark.id];
      if (old == null || mark.stamp > old) wanted[mark.id] = mark.stamp;
    }
    // The mark of a removed device must stay.
    for (final row
        in await db
            .customSelect(
              "SELECT id FROM records WHERE kind = 'device' "
              'AND id IN (SELECT value FROM json_each(?))',
              variables: [Variable(jsonEncode(wanted.keys.toList()))],
            )
            .get()) {
      wanted.remove(row.read<String>('id'));
    }
    if (wanted.isEmpty) return {};
    final sent = {...wanted};

    // Take all that belongs to the records with them.
    var open = wanted.keys.toSet();
    while (open.isNotEmpty) {
      final rows = await db
          .customSelect(
            'SELECT id, owner FROM records '
            'WHERE owner IN (SELECT value FROM json_each(?))',
            variables: [Variable(jsonEncode(open.toList()))],
          )
          .get();
      open = {};
      for (final row in rows) {
        final id = row.read<String>('id');
        final stamp = wanted[row.read<String>('owner')]!;
        final old = wanted[id];
        if (old == null || stamp > old) {
          wanted[id] = stamp;
          open.add(id);
        }
      }
    }

    final ids = jsonEncode(wanted.keys.toList());
    const among = 'IN (SELECT value FROM json_each(?))';
    final known = {
      for (final row
          in await db
              .customSelect(
                'SELECT id, stamp FROM purges WHERE id $among',
                variables: [Variable(ids)],
              )
              .get())
        row.read<String>('id'): Stamp.parse(row.read<String>('stamp')),
    };
    final rows = <PurgesCompanion>[];
    for (final MapEntry(key: id, value: stamp) in wanted.entries) {
      final old = known[id];
      if (old != null && !(stamp > old)) continue;
      rows.add(
        PurgesCompanion.insert(
          id: id,
          stamp: '$stamp',
          seq: ++_seq,
          // The other device does not know a marker that this device adds or
          // makes later.
          origin: Value(sent[id] == stamp ? origin : null),
        ),
      );
    }
    final states = await _load(wanted.keys);
    if (result != null) result.erased += states.length;
    if (!local) {
      for (final state in states.values) {
        final edited = state.fields.values.any(
          (field) =>
              field.stamp > wanted[state.id]! && field.stamp.device == deviceId,
        );
        if (edited) {
          await _notice(NoticeKind.erasedElsewhere, state.id, state.kind.name);
        }
      }
    }
    final hashes = {
      for (final state in states.values)
        if (state.kind == RecordKind.photo) state.text('hash'),
    };
    await db.batch((batch) {
      batch.insertAll(db.purges, rows, mode: InsertMode.insertOrReplace);
    });
    for (final (table, column) in [
      ('registers', 'record_id'),
      ('changes', 'record_id'),
      ('notices', 'record_id'),
      ('records', 'id'),
      ('types', 'id'),
      ('collections', 'id'),
      ('things', 'id'),
      ('copies', 'id'),
      ('sets', 'id'),
      ('set_entries', 'id'),
      ('locations', 'id'),
      ('loans', 'id'),
      ('copy_values', 'id'),
      ('photos', 'id'),
      ('tags', 'id'),
      ('thing_tags', 'thing_id'),
      ('thing_tags', 'tag_id'),
      ('saved_views', 'id'),
      ('devices', 'id'),
      ('thing_search', 'id'),
    ]) {
      if (table == 'notices') {
        // Keep the notices that this merge made. They hold only a kind.
        await db.customStatement(
          "DELETE FROM notices WHERE kind != 'erasedElsewhere' "
          'AND record_id $among',
          [ids],
        );
        continue;
      }
      await db.customUpdate(
        'DELETE FROM $table WHERE $column $among',
        variables: [Variable(ids)],
        updates: {...db.allTables.where((t) => t.actualTableName == table)},
      );
    }
    await _eraseReferences(wanted.keys.toSet());
    if (states.values.any((s) => s.kind == RecordKind.location)) {
      await _projectLocations();
    }
    final orphans = <String>{};
    for (final hash in hashes.nonNulls) {
      final used = await db
          .customSelect(
            'SELECT 1 FROM photos WHERE hash = ? LIMIT 1',
            variables: [Variable(hash)],
          )
          .get();
      if (used.isEmpty) orphans.add(hash);
    }
    return orphans;
  }

  /// Removes erased tag links, so that no name of a register keeps them.
  Future<void> _eraseReferences(Set<String> ids) async {
    await db.customStatement(
      'DELETE FROM changes WHERE field IN '
      "(SELECT 'tag:' || value FROM json_each(?))",
      [jsonEncode(ids.toList())],
    );
  }

  // -------------------------------------------------------------------------
  // The tables for the screens
  // -------------------------------------------------------------------------

  Future<void> _project(
    Map<RecordKind, Set<String>> touched,
    Map<String, _State> states,
  ) async {
    final types = touched[RecordKind.type] ?? const <String>{};
    final collections = touched[RecordKind.collection] ?? const <String>{};
    // Each edit of a thing touches its collection. Only a collection with a new
    // type changes its things.
    final typeBefore = {
      for (final row in await (db.select(
        db.collections,
      )..where((c) => c.id.isIn(collections))).get())
        row.id: row.typeId,
    };
    final newCollections = [
      for (final id in collections)
        if (typeBefore[id] != (states[id]!.text('type') ?? '')) id,
    ];
    await db.batch((batch) {
      for (final id in types) {
        final state = states[id]!;
        final type = _composeType(state);
        batch.insert(
          db.types,
          TypesCompanion.insert(
            id: id,
            name: type.name,
            definition: jsonEncode(type.toJson()),
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in collections) {
        final state = states[id]!;
        batch.insert(
          db.collections,
          CollectionsCompanion.insert(
            id: id,
            typeId: state.text('type') ?? '',
            name: state.text('name') ?? '',
            color: Value(state.integer('color')),
            position: state.real('position') ?? 0,
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });

    // A type gives the title and the identity of its items.
    final things = {...?touched[RecordKind.thing]};
    if (types.isNotEmpty || newCollections.isNotEmpty) {
      final rows = await db
          .customSelect(
            'SELECT id FROM records WHERE kind = ? AND owner IN ('
            'SELECT value FROM json_each(?) UNION '
            'SELECT id FROM collections WHERE type_id IN '
            '(SELECT value FROM json_each(?)))',
            variables: [
              const Variable('thing'),
              Variable(jsonEncode(newCollections)),
              Variable(jsonEncode(types.toList())),
            ],
          )
          .get();
      final more = {
        for (final row in rows)
          if (things.add(row.read<String>('id'))) row.read<String>('id'),
      };
      states.addAll(await _load(more.where((id) => !states.containsKey(id))));
    }
    if (things.isNotEmpty) await _projectThings(things, states);
    if (touched[RecordKind.location] != null) await _projectLocations();

    await db.batch((batch) {
      for (final id in touched[RecordKind.copy] ?? const <String>{}) {
        final state = states[id]!;
        final paid = readMoney(state['paid']);
        batch.insert(
          db.copies,
          CopiesCompanion.insert(
            id: id,
            thingId: state.owner ?? '',
            condition: Value(state.text('condition')),
            paidMinor: Value(paid?.minor),
            paidCurrency: Value(paid?.currency),
            acquired: Value(state.text('acquired')),
            locationId: Value(state.text('location')),
            notes: state.text('notes') ?? '',
            fieldValues: jsonEncode(state.values),
            createdAt: state.createdAt,
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.set] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.sets,
          SetsCompanion.insert(
            id: id,
            collectionId: state.owner ?? '',
            name: state.text('name') ?? '',
            checklistId: Value(state.text('checklist')),
            checklistVersion: Value(state.integer('checklistVersion')),
            author: state.text('author') ?? '',
            source: Value(state.text('source')),
            createdAt: state.createdAt,
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.entry] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.setEntries,
          SetEntriesCompanion.insert(
            id: id,
            setId: state.owner ?? '',
            checklistEntryId: Value(state.text('checklistEntry')),
            label: state.text('label') ?? '',
            number: Value(state.text('number')),
            variant: Value(state.text('variant')),
            fieldValues: jsonEncode(state.values),
            thingId: Value(state.text('thing')),
            position: state.real('position') ?? 0,
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.loan] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.loans,
          LoansCompanion.insert(
            id: id,
            copyId: state.owner ?? '',
            borrower: state.text('borrower') ?? '',
            dateOut: state.text('out') ?? '',
            dateDue: Value(state.text('due')),
            dateReturned: Value(state.text('returned')),
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.value] ?? const <String>{}) {
        final state = states[id]!;
        final money = readMoney(state['money']);
        batch.insert(
          db.copyValues,
          CopyValuesCompanion.insert(
            id: id,
            copyId: state.owner ?? '',
            minor: money?.minor ?? 0,
            currency: money?.currency ?? '',
            date: state.text('date') ?? '',
            source: state.text('source') ?? '',
            alive: state.alive && money != null,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.photo] ?? const <String>{}) {
        final state = states[id]!;
        final hash = state.text('hash') ?? '';
        batch.insert(
          db.photos,
          PhotosCompanion.insert(
            id: id,
            ownerId: state.owner ?? '',
            hash: isPhotoHash(hash) ? hash : '',
            position: state.real('position') ?? 0,
            alive: state.alive && isPhotoHash(hash),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.tag] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.tags,
          TagsCompanion.insert(
            id: id,
            name: state.text('name') ?? '',
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.view] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.savedViews,
          SavedViewsCompanion.insert(
            id: id,
            collectionId: state.owner ?? '',
            name: state.text('name') ?? '',
            definition: jsonEncode(state['definition'] ?? const {}),
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final id in touched[RecordKind.device] ?? const <String>{}) {
        final state = states[id]!;
        batch.insert(
          db.devices,
          DevicesCompanion.insert(
            id: id,
            name: state.text('name') ?? '',
            // A device that the user removed cannot take this back.
            removed: state.fields.containsKey('removed'),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _projectThings(
    Set<String> ids,
    Map<String, _State> states,
  ) async {
    final typeOf = <String, TypeDef>{};
    final owners = {for (final id in ids) ?states[id]?.owner};
    final rows = await db
        .customSelect(
          'SELECT c.id AS id, t.definition AS definition FROM collections c '
          'JOIN types t ON t.id = c.type_id '
          'WHERE c.id IN (SELECT value FROM json_each(?))',
          variables: [Variable(jsonEncode(owners.toList()))],
        )
        .get();
    final parsed = <String, TypeDef>{};
    for (final row in rows) {
      final text = row.read<String>('definition');
      typeOf[row.read<String>('id')] = parsed[text] ??= readStoredType(text);
    }
    await db.batch((batch) {
      batch.customStatement(
        'DELETE FROM thing_search WHERE id IN (SELECT value FROM json_each(?))',
        [jsonEncode(ids.toList())],
      );
      batch.customStatement(
        'DELETE FROM thing_tags WHERE thing_id IN '
        '(SELECT value FROM json_each(?))',
        [jsonEncode(ids.toList())],
        [TableUpdate.onTable(db.thingTags)],
      );
      for (final id in ids) {
        final state = states[id];
        if (state == null) continue;
        final type = typeOf[state.owner];
        final stored = state.values;
        final values = type?.calculate(stored) ?? stored;
        final title = type?.titleOf(values) ?? '';
        final alive = state.alive;
        batch.insert(
          db.things,
          ThingsCompanion.insert(
            id: id,
            collectionId: state.owner ?? '',
            title: title,
            sortTitle: foldText(title),
            fieldValues: jsonEncode(values),
            wanted: state['wanted'] == true,
            identityKey: Value(type?.identityOf(values)),
            createdAt: state.createdAt,
            updatedAt: state.updatedAt,
            alive: alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
        if (alive) {
          final hidden = {
            for (final field in type?.thingFields ?? const <FieldDef>[])
              if (field.hidden) field.key,
          };
          batch.customStatement(
            'INSERT INTO thing_search(id, body) VALUES (?, ?)',
            [
              id,
              indexText(
                [
                  for (final entry in values.entries)
                    if (!hidden.contains(entry.key) && entry.value is! bool)
                      displayText(entry.value),
                ].join('\n'),
              ),
            ],
          );
        }
        for (final entry in state.fields.entries) {
          if (entry.key.startsWith('tag:') && entry.value.value == true) {
            batch.insert(
              db.thingTags,
              ThingTagsCompanion.insert(
                thingId: id,
                tagId: entry.key.substring(4),
              ),
              mode: InsertMode.insertOrReplace,
            );
          }
        }
      }
    });
  }

  /// Breaks each loop at the location that moved last.
  ///
  /// This reads only the registers, so each device gets the same result.
  Future<void> _projectLocations() async {
    final ids = await db
        .customSelect("SELECT id FROM records WHERE kind = 'location'")
        .map((row) => row.read<String>('id'))
        .get();
    final states = await _load(ids);
    final parents = <String, String?>{
      for (final state in states.values)
        state.id: states.containsKey(state.text('parent'))
            ? state.text('parent')
            : null,
    };
    final freed = <String>{};
    final done = <String>{};
    for (final start in states.keys.toList()..sort()) {
      final path = <String>[];
      String? at = start;
      while (at != null && !done.contains(at) && !path.contains(at)) {
        path.add(at);
        at = parents[at];
      }
      if (at != null && path.contains(at)) {
        final loop = path.sublist(path.indexOf(at));
        loop.sort(
          (a, b) => states[a]!.fields['parent']!.stamp.compareTo(
            states[b]!.fields['parent']!.stamp,
          ),
        );
        freed.add(loop.last);
      }
      done.addAll(path);
    }
    final before = {
      for (final row in await db.select(db.locations).get())
        if (row.freed) row.id,
    };
    for (final id in freed.difference(before)) {
      await _notice(NoticeKind.locationLoop, id, states[id]!.label);
    }
    await db.batch((batch) {
      for (final state in states.values) {
        final free = freed.contains(state.id);
        batch.insert(
          db.locations,
          LocationsCompanion.insert(
            id: state.id,
            name: state.text('name') ?? '',
            parentId: Value(free ? null : parents[state.id]),
            freed: free,
            alive: state.alive,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// Makes a type from its parts. Each part merges alone, so two devices that
  /// add a field while they are apart keep the two fields.
  static TypeDef _composeType(_State state) {
    final thing = <(double, FieldDef)>[];
    final copy = <(double, FieldDef)>[];
    for (final entry in state.fields.entries) {
      if (!entry.key.startsWith('f:')) continue;
      final part = entry.value.value;
      if (part is! Map<String, Object?>) continue;
      try {
        final field = FieldDef.fromJson(part['def'], entry.key);
        final at = part['at'];
        (part['in'] == 'copy' ? copy : thing).add((
          at is num ? at.toDouble() : 0,
          field,
        ));
      } on InvalidFileException {
        // Keep the register. A newer version of the app can read it.
      }
    }
    int compare((double, FieldDef) a, (double, FieldDef) b) {
      final order = a.$1.compareTo(b.$1);
      return order != 0 ? order : a.$2.key.compareTo(b.$2.key);
    }

    thing.sort(compare);
    copy.sort(compare);
    final keys = {for (final field in thing) field.$2.key};
    List<String> texts(String name) => switch (state[name]) {
      final List<Object?> list => list.whereType<String>().toList(),
      _ => const [],
    };
    String? known(String name) {
      final key = state.text(name);
      return keys.contains(key) ? key : null;
    }

    var lookups = const <LookupDef>[];
    final rawLookup = state['lookup'];
    if (rawLookup != null) {
      try {
        lookups = LookupDef.readAll(rawLookup, keys);
      } on InvalidFileException {
        lookups = const [];
      }
    }
    return TypeDef(
      id: state.id,
      version: state.integer('version') ?? 1,
      name: state.text('name') ?? '',
      author: state.text('author') ?? '',
      icon: state.text('icon') ?? 'shapes',
      about: state.text('about') ?? '',
      notes: state.text('notes') ?? '',
      one: state.text('one') ?? 'item',
      many: state.text('many') ?? 'items',
      shape: CardShape.values.firstWhere(
        (shape) => shape.id == state.text('shape'),
        orElse: () => CardShape.square,
      ),
      thingFields: [for (final field in thing) field.$2],
      copyFields: [for (final field in copy) field.$2],
      conditions: texts('conditions'),
      title: known('title') ?? (keys.isEmpty ? '' : thing.first.$2.key),
      subtitle: known('subtitle'),
      badge: known('badge'),
      carryOver: texts('carryOver'),
      identity: texts('identity').where(keys.contains).toList(),
      lookups: lookups,
    );
  }

  /// The edit that saves [type], part by part.
  static Edit typeEdit(TypeDef type) => Edit(RecordKind.type, type.id, {
    'version': type.version,
    'name': type.name,
    'author': type.author,
    'icon': type.icon,
    'about': type.about,
    'notes': type.notes,
    'one': type.one,
    'many': type.many,
    'shape': type.shape.id,
    'conditions': type.conditions,
    'title': type.title,
    'subtitle': type.subtitle,
    'badge': type.badge,
    'carryOver': type.carryOver,
    'identity': type.identity,
    'lookup': LookupDef.writeAll(type.lookups),
    for (final (i, field) in type.thingFields.indexed)
      'f:${field.key}': {'in': 'thing', 'at': i, 'def': field.toJson()},
    for (final (i, field) in type.copyFields.indexed)
      'f:${field.key}': {'in': 'copy', 'at': i, 'def': field.toJson()},
  });

  // -------------------------------------------------------------------------
  // Reading the registers, for sync, backup, and export
  // -------------------------------------------------------------------------

  /// Reads the next rows after [seq] that did not come from [exceptFrom].
  Future<({List<RecordPatch> patches, List<PurgeMark> purges, int last})>
  readSince(int seq, {String? exceptFrom, int limit = 2000}) async {
    final rows = await db
        .customSelect(
          'SELECT r.record_id AS id, k.kind AS kind, r.field AS field, '
          'r.value AS value, r.stamp AS stamp, r.seq AS seq, '
          'r.origin AS origin FROM registers r '
          'JOIN records k ON k.id = r.record_id WHERE r.seq > ? '
          "UNION ALL SELECT id, '', '', '', stamp, seq, origin FROM purges "
          'WHERE seq > ? ORDER BY seq LIMIT ?',
          variables: [Variable(seq), Variable(seq), Variable(limit)],
        )
        .get();
    final patches = <String, RecordPatch>{};
    final purges = <PurgeMark>[];
    var last = seq;
    for (final row in rows) {
      last = row.read<int>('seq');
      if (exceptFrom != null &&
          row.readNullable<String>('origin') == exceptFrom) {
        continue;
      }
      final id = row.read<String>('id');
      final stamp = Stamp.parse(row.read<String>('stamp'));
      final kind = RecordKind.of(row.read<String>('kind'));
      if (kind == null) {
        purges.add(PurgeMark(id, stamp));
        continue;
      }
      (patches[id] ??= RecordPatch(id, kind, {})).fields[row.read<String>(
        'field',
      )] = (
        value: jsonDecode(row.read<String>('value')),
        stamp: stamp,
      );
    }
    return (patches: patches.values.toList(), purges: purges, last: last);
  }

  // -------------------------------------------------------------------------
  // Care
  // -------------------------------------------------------------------------

  /// Corrects the stamps that this device made while its clock was wrong.
  ///
  /// The order of the changes stays the same.
  Future<int> repairFutureStamps() async {
    if (!clock.isAhead) return 0;
    final limit = clock.wallMillis + maxClockDrift.inMilliseconds;
    final from = '${Stamp(limit, 0, '0' * 8 + clock.device.substring(8))}';
    var count = 0;
    await _change(() async {
      // Some stamps are a little in the future, and they stay. The corrected
      // stamps and the next edits come after them.
      final kept = await db
          .customSelect(
            'SELECT max(stamp) AS stamp FROM ('
            'SELECT max(stamp) AS stamp FROM registers WHERE stamp <= ?1 '
            'UNION ALL SELECT max(stamp) FROM purges WHERE stamp <= ?1 '
            'UNION ALL SELECT max(stamp) FROM changes WHERE stamp <= ?1)',
            variables: [Variable(from)],
          )
          .getSingle();
      clock.reset(Stamp(clock.wallMillis, 0, clock.device));
      if (kept.readNullable<String>('stamp') case final String last) {
        clock.see(Stamp.parse(last));
      }
      final stamps = await db
          .customSelect(
            'SELECT stamp FROM registers WHERE stamp > ?1 '
            'UNION SELECT stamp FROM purges WHERE stamp > ?1 '
            'UNION SELECT stamp FROM changes WHERE stamp > ?1 ORDER BY stamp',
            variables: [Variable(from)],
          )
          .map((row) => row.read<String>('stamp'))
          .get();
      final fresh = jsonEncode({
        for (final old in stamps) old: '${clock.next()}',
      });
      // Each row needs its own number, because the sync reads in parts.
      for (final (table, key) in [
        ('registers', 'record_id, field'),
        ('purges', 'id'),
      ]) {
        final rows = await db
            .customSelect(
              'SELECT $key FROM $table '
              'WHERE stamp IN (SELECT key FROM json_each(?)) ORDER BY stamp',
              variables: [Variable(fresh)],
            )
            .get();
        await db.batch((batch) {
          for (final row in rows) {
            final names = key.split(', ');
            batch.customStatement(
              'UPDATE $table SET origin = NULL, seq = ?, stamp = '
              '(SELECT value FROM json_each(?) WHERE key = stamp) '
              'WHERE ${names.map((name) => '$name = ?').join(' AND ')}',
              [++_seq, fresh, for (final name in names) row.data[name]],
            );
          }
        });
      }
      await db.customStatement(
        'UPDATE changes SET stamp = '
        '(SELECT value FROM json_each(?1) WHERE key = stamp) '
        'WHERE stamp IN (SELECT key FROM json_each(?1))',
        [fresh],
      );
      count = stamps.length;
    });
    return count;
  }

  /// Removes old history. A merge does not need it.
  Future<void> compactHistory({Duration keep = const Duration(days: 365)}) {
    final limit = clock.wallMillis - keep.inMilliseconds;
    if (limit <= 0) return Future.value();
    return db.customStatement('DELETE FROM changes WHERE stamp < ?', [
      limit.toRadixString(16).padLeft(12, '0'),
    ]);
  }

  /// All registers as text, for a comparison of two devices in a test.
  Future<String> fingerprint() async {
    final rows = await db
        .customSelect(
          'SELECT record_id, field, value, stamp FROM registers '
          "UNION ALL SELECT id, '', '', stamp FROM purges ORDER BY 1, 2",
        )
        .get();
    return rows.map((row) => row.data.values.join('|')).join('\n');
  }
}

class _Undo implements Exception {
  const _Undo();
}

/// An amount in whole minor units, for example cents.
class Money {
  const Money(this.minor, this.currency);

  final int minor;
  final String currency;

  Map<String, Object?> toJson() => {'minor': minor, 'currency': currency};

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);
}

final _currencyPattern = RegExp(r'^[A-Z]{3}$');

/// Reads an amount. The amount and its currency are one value, so a merge
/// cannot mix the amount of one device with the currency of another.
Money? readMoney(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final minor = json['minor'];
  final currency = json['currency'];
  if (minor is! int || currency is! String) return null;
  return _currencyPattern.hasMatch(currency) ? Money(minor, currency) : null;
}

final _hashPattern = RegExp(r'^[0-9a-f]{64}$');

/// Tells if [text] is the SHA-256 hash of a photo. The name of a file comes
/// from this text, so it must not hold a path.
bool isPhotoHash(String text) => _hashPattern.hasMatch(text);

/// Reads a type that the database holds.
///
/// A merge of two edits can give a type that the strict check of a file
/// refuses, so this check accepts more.
TypeDef readStoredType(String definition) {
  final json = jsonDecode(definition) as Map<String, Object?>;
  final card = json['card'] as Map<String, Object?>;
  final noun = json['noun'] as Map<String, Object?>;
  List<FieldDef> fields(String name) => [
    for (final field in json[name] as List<Object?>)
      FieldDef.fromJson(field, name),
  ];
  List<String> texts(String name) =>
      (json[name] as List<Object?>? ?? const []).cast<String>().toList();
  final thingFields = fields('thingFields');
  return TypeDef(
    id: json['id'] as String,
    version: json['version'] as int,
    name: json['name'] as String,
    author: json['author'] as String? ?? '',
    icon: json['icon'] as String? ?? 'shapes',
    about: json['about'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    one: noun['one'] as String,
    many: noun['many'] as String,
    shape: CardShape.values.firstWhere((s) => s.id == card['shape']),
    thingFields: thingFields,
    copyFields: fields('copyFields'),
    conditions: texts('conditions'),
    title: card['title'] as String,
    subtitle: card['subtitle'] as String?,
    badge: card['badge'] as String?,
    carryOver: texts('carryOver'),
    identity: texts('identity'),
    lookups: LookupDef.readAll(json['lookup'], {
      for (final field in thingFields) field.key,
    }),
  );
}
