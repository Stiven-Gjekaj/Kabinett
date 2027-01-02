import 'dart:convert';

import 'package:drift/drift.dart';

import 'checklist.dart';
import 'database.dart';
import 'field.dart';
import 'ids.dart';
import 'store.dart';
import 'text.dart';
import 'type_def.dart';

/// How a change of a field kind goes for the values that exist.
class FieldConversion {
  FieldConversion(this.field);

  final FieldDef field;
  int converted = 0;

  /// The values that do not fit. The app keeps each one as it is.
  int kept = 0;
  final examples = <String>[];
}

/// What a new version of a type does to the items.
class TypeChange {
  TypeChange(this.before, this.after);

  final TypeDef before;
  final TypeDef after;
  final added = <FieldDef>[];
  final removed = <FieldDef>[];
  final relabelled = <FieldDef>[];
  final conversions = <FieldConversion>[];
}

/// What happened when the user removed the mark of a set entry.
enum UnmarkResult { done, hasDetails }

class SetProgress {
  const SetProgress(this.owned, this.total);
  final int owned;
  final int total;
}

/// An entry of a set, with the number of copies that the user owns.
class EntryState {
  const EntryState(this.row, this.copies);
  final EntryRow row;
  final int copies;
  bool get owned => copies > 0;
}

/// The operations of the app on a collection.
///
/// It turns each action of the user into edits, and the store saves them.
class Library {
  Library(this.store);

  final Store store;

  KabinettDatabase get db => store.db;

  /// Derives an id that no erased record used.
  ///
  /// An erased id never comes back. If the user marks an entry again after a
  /// purge, the thing needs the next id.
  Future<String> _derive(List<String> parts) async {
    for (var round = 0; ; round++) {
      final id = _derived(parts, round);
      final erased = await (db.select(
        db.purges,
      )..where((p) => p.id.equals(id))).getSingleOrNull();
      if (erased == null) return id;
    }
  }

  static String _derived(List<String> parts, int round) =>
      derivedId([...parts, if (round > 0) '$round']);

  // -------------------------------------------------------------------------
  // Types and collections
  // -------------------------------------------------------------------------

  Future<TypeDef?> type(String id) async {
    final row = await (db.select(
      db.types,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : readStoredType(row.definition);
  }

  Future<TypeDef?> typeOfCollection(String collectionId) async {
    final row = await (db.select(
      db.collections,
    )..where((c) => c.id.equals(collectionId))).getSingleOrNull();
    return row == null ? null : type(row.typeId);
  }

  /// Installs a type that the library does not have yet.
  Future<void> installType(TypeDef type) => store.write([
    Edit(RecordKind.type, type.id, {
      ...Store.typeEdit(type).fields,
      deletedField: false,
    }),
  ]);

  /// Tells what [next] does to the items, and changes nothing.
  Future<TypeChange> previewType(TypeDef next) async {
    final before = (await type(next.id))!;
    final change = TypeChange(before, next);
    for (final (old, fresh, onCopy) in [
      (before.thingFields, next.thingFields, false),
      (before.copyFields, next.copyFields, true),
    ]) {
      final byKey = {for (final field in old) field.key: field};
      for (final field in fresh) {
        final previous = byKey.remove(field.key);
        if (previous == null || (previous.hidden && !field.hidden)) {
          change.added.add(field);
        } else if (!previous.hidden && field.hidden) {
          change.removed.add(field);
        } else if (previous.label != field.label) {
          change.relabelled.add(field);
        }
        if (previous != null && _needsConversion(previous, field)) {
          final conversion = FieldConversion(field);
          for (final (_, value) in await _valuesOf(next.id, field, onCopy)) {
            if (field.problemWith(value) == null) continue;
            if (field.convert(value) != null) {
              conversion.converted++;
            } else {
              conversion.kept++;
              if (conversion.examples.length < 5) {
                conversion.examples.add(displayText(value));
              }
            }
          }
          if (conversion.converted + conversion.kept > 0) {
            change.conversions.add(conversion);
          }
        }
      }
      change.removed.addAll(byKey.values.where((field) => !field.hidden));
    }
    return change;
  }

  static bool _needsConversion(FieldDef before, FieldDef after) =>
      after.kind != FieldKind.calculated &&
      (before.kind != after.kind ||
          before.options.any((option) => !after.options.contains(option)));

  Future<List<(String id, Object value)>> _valuesOf(
    String typeId,
    FieldDef field,
    bool onCopy,
  ) async {
    final rows = await db
        .customSelect(
          'SELECT r.record_id AS id, r.value AS value FROM registers r '
          'JOIN records k ON k.id = r.record_id '
          '${onCopy ? 'JOIN records o ON o.id = k.owner ' : ''}'
          'JOIN collections c ON c.id = ${onCopy ? 'o' : 'k'}.owner '
          'WHERE r.field = ? AND k.kind = ? AND c.type_id = ?',
          variables: [
            Variable('v:${field.key}'),
            Variable(onCopy ? 'copy' : 'thing'),
            Variable(typeId),
          ],
        )
        .get();
    return [
      for (final row in rows)
        if (jsonDecode(row.read<String>('value')) case final Object value)
          (row.read<String>('id'), value),
    ];
  }

  /// Saves a changed type and converts the values that fit.
  ///
  /// A field that [next] does not have becomes hidden, and keeps its values.
  Future<void> applyType(TypeDef next) async {
    final before = await type(next.id);
    if (before == null) return installType(next);
    final newKeys = {
      for (final field in [...next.thingFields, ...next.copyFields]) field.key,
    };
    List<FieldDef> keep(List<FieldDef> old, List<FieldDef> fresh) => [
      ...fresh,
      for (final field in old)
        if (!newKeys.contains(field.key)) field.copyWith(hidden: true),
    ];
    final whole = next.copyWith(
      thingFields: keep(before.thingFields, next.thingFields),
      copyFields: keep(before.copyFields, next.copyFields),
    );
    final edits = [Store.typeEdit(whole)];
    for (final (old, fresh, onCopy) in [
      (before.thingFields, next.thingFields, false),
      (before.copyFields, next.copyFields, true),
    ]) {
      final byKey = {for (final field in old) field.key: field};
      for (final field in fresh) {
        final previous = byKey[field.key];
        if (previous == null || !_needsConversion(previous, field)) continue;
        for (final (id, value) in await _valuesOf(next.id, field, onCopy)) {
          if (field.problemWith(value) == null) continue;
          final converted = field.convert(value);
          if (converted == null) continue;
          edits.add(
            Edit(onCopy ? RecordKind.copy : RecordKind.thing, id, {
              'v:${field.key}': converted,
            }),
          );
        }
      }
    }
    await store.write(edits);
  }

  Future<String> addCollection(TypeDef type, String name, {int? color}) async {
    final existing = await this.type(type.id);
    final id = newId();
    final last = await db
        .customSelect('SELECT coalesce(max(position), 0) AS p FROM collections')
        .getSingle();
    await store.write([
      if (existing == null) Store.typeEdit(type),
      Edit(RecordKind.collection, id, {
        'type': type.id,
        'name': name,
        'color': color,
        'position': last.read<double>('p') + 1,
      }),
    ]);
    return id;
  }

  // -------------------------------------------------------------------------
  // Things and copies
  // -------------------------------------------------------------------------

  /// The things that are the same as an item with these values.
  Future<List<ThingRow>> duplicatesOf(
    String collectionId,
    Map<String, Object?> values, {
    String? except,
  }) async {
    final type = await typeOfCollection(collectionId);
    final identity = type?.identityOf(type.calculate(values));
    if (identity == null) return const [];
    return (db.select(db.things)..where(
          (t) =>
              t.collectionId.equals(collectionId) &
              t.identityKey.equals(identity) &
              t.alive &
              (except == null
                  ? const Constant(true)
                  : t.id.equals(except).not()),
        ))
        .get();
  }

  Edit _thingEdit(
    String id,
    String? collectionId,
    Map<String, Object?> values, {
    bool? wanted,
  }) => Edit(RecordKind.thing, id, {
    'owner': ?collectionId,
    if (collectionId != null) 'created': store.clock.wallMillis,
    'wanted': ?wanted,
    for (final entry in values.entries) 'v:${entry.key}': entry.value,
  });

  /// Saves a new thing. [copies] is 0 for an item on the wishlist.
  Future<String> addThing(
    String collectionId,
    Map<String, Object?> values, {
    int copies = 1,
    bool wanted = false,
    Map<String, Object?> copyFields = const {},
  }) async {
    final ids = await addThings(collectionId, [
      (values: values, copies: copies, wanted: wanted, copyFields: copyFields),
    ]);
    return ids.single;
  }

  /// Saves many things in one transaction, for a batch or an import.
  Future<List<String>> addThings(
    String collectionId,
    List<
      ({
        Map<String, Object?> values,
        int copies,
        bool wanted,
        Map<String, Object?> copyFields,
      })
    >
    things,
  ) async {
    final edits = <Edit>[];
    final ids = <String>[];
    for (final thing in things) {
      final id = newId();
      ids.add(id);
      edits.add(
        _thingEdit(id, collectionId, thing.values, wanted: thing.wanted),
      );
      for (var i = 0; i < thing.copies; i++) {
        edits.add(_copyEdit(newId(), id, thing.copyFields));
      }
    }
    await db.transaction(() async {
      await store.write(edits);
      await linkThings(collectionId, ids);
    });
    return ids;
  }

  Future<void> editThing(
    String id,
    Map<String, Object?> values, {
    bool? wanted,
  }) => store.write([_thingEdit(id, null, values, wanted: wanted)]);

  Edit _copyEdit(String id, String thingId, Map<String, Object?> fields) =>
      Edit(RecordKind.copy, id, {
        'owner': thingId,
        'created': store.clock.wallMillis,
        ...fields,
      });

  /// Adds a copy. The thing leaves the wishlist, because the user has it now.
  Future<String> addCopy(
    String thingId, {
    Map<String, Object?> fields = const {},
  }) async {
    final id = newId();
    await store.write([
      _copyEdit(id, thingId, fields),
      Edit(RecordKind.thing, thingId, {'wanted': false}),
    ]);
    return id;
  }

  Future<void> editCopy(String id, Map<String, Object?> fields) =>
      store.write([Edit(RecordKind.copy, id, fields)]);

  // -------------------------------------------------------------------------
  // Sets
  // -------------------------------------------------------------------------

  Future<String> addSet(
    String collectionId,
    String name, {
    List<ChecklistEntry> entries = const [],
  }) async {
    final id = newId();
    await store.write([
      Edit(RecordKind.set, id, {
        'owner': collectionId,
        'name': name,
        'created': store.clock.wallMillis,
      }),
      for (final (i, entry) in entries.indexed)
        _entryEdit(newId(), id, entry, i.toDouble()),
    ]);
    await _linkSet(collectionId, id);
    return id;
  }

  Edit _entryEdit(
    String id,
    String setId,
    ChecklistEntry entry,
    double position, {
    bool fromChecklist = false,
  }) => Edit(RecordKind.entry, id, {
    'owner': setId,
    if (fromChecklist) 'checklistEntry': entry.id,
    'label': entry.label,
    'number': entry.number,
    'variant': entry.variant,
    'position': position,
    for (final value in entry.values.entries) 'v:${value.key}': value.value,
  });

  Future<void> addEntries(String setId, List<ChecklistEntry> entries) async {
    final row = await db
        .customSelect(
          'SELECT coalesce(max(position), 0) AS p FROM set_entries '
          'WHERE set_id = ?',
          variables: [Variable(setId)],
        )
        .getSingle();
    final start = row.read<double>('p') + 1;
    await store.write([
      for (final (i, entry) in entries.indexed)
        _entryEdit(newId(), setId, entry, start + i),
    ]);
    final set = await _set(setId);
    await _linkSet(set.collectionId, setId);
  }

  Future<SetRow> _set(String id) =>
      (db.select(db.sets)..where((s) => s.id.equals(id))).getSingle();

  /// The set that a checklist has in a collection, if there is one.
  Future<SetRow?> setOfChecklist(String collectionId, String checklistId) =>
      (db.select(db.sets)..where(
            (s) =>
                s.collectionId.equals(collectionId) &
                s.checklistId.equals(checklistId) &
                s.alive,
          ))
          .get()
          .then((rows) => rows.firstOrNull);

  Future<ChecklistChanges> previewChecklist(
    String setId,
    Checklist checklist,
  ) async => ChecklistChanges(await _entriesAsList(setId), checklist);

  Future<List<ChecklistEntry>> _entriesAsList(String setId) async {
    final rows =
        await (db.select(db.setEntries)
              ..where((e) => e.setId.equals(setId) & e.alive)
              ..orderBy([(e) => OrderingTerm(expression: e.position)]))
            .get();
    return [
      for (final row in rows)
        ChecklistEntry(
          id: row.checklistEntryId ?? row.id,
          label: row.label,
          number: row.number,
          variant: row.variant,
          values: jsonDecode(row.fieldValues) as Map<String, Object?>,
        ),
    ];
  }

  /// Installs a checklist, or changes the set to a newer version of it.
  ///
  /// Two devices get the same ids. A removed entry leaves the set, but the
  /// thing and its copies stay.
  Future<String> installChecklist(
    String collectionId,
    Checklist checklist,
  ) async {
    final existing = await setOfChecklist(collectionId, checklist.id);
    final setId =
        existing?.id ?? await _derive([collectionId, 'set', checklist.id]);
    final rows = {
      for (final row in await (db.select(
        db.setEntries,
      )..where((e) => e.setId.equals(setId))).get())
        row.checklistEntryId ?? row.id: row,
    };
    // A checklist can have thousands of entries, so read this one time.
    final erased = {for (final row in await db.select(db.purges).get()) row.id};
    String newEntry(String entry) {
      var round = 0;
      String id() => _derived([setId, 'entry', entry], round);
      while (erased.contains(id())) {
        round++;
      }
      return id();
    }

    final edits = [
      Edit(RecordKind.set, setId, {
        'owner': collectionId,
        'name': checklist.name,
        'author': checklist.author,
        'checklist': checklist.id,
        'checklistVersion': checklist.version,
        'source': checklist.source,
        if (existing == null) 'created': store.clock.wallMillis,
        deletedField: false,
      }),
    ];
    for (final (i, entry) in checklist.entries.indexed) {
      final row = rows.remove(entry.id);
      final id = row?.id ?? newEntry(entry.id);
      final edit = _entryEdit(
        id,
        setId,
        entry,
        i.toDouble(),
        fromChecklist: true,
      );
      if (row != null) {
        final old = jsonDecode(row.fieldValues) as Map<String, Object?>;
        for (final key in old.keys) {
          edit.fields.putIfAbsent('v:$key', () => null);
        }
        if (!row.alive) edit.fields[deletedField] = false;
      }
      edits.add(edit);
    }
    for (final row in rows.values) {
      if (row.alive) edits.add(Edit.delete(RecordKind.entry, row.id));
    }
    await store.write(edits);
    await _linkSet(collectionId, setId);
    return setId;
  }

  /// The id of the checklist that [checklistOf] makes from a set.
  static String checklistIdOf(String setId) => derivedId([setId, 'checklist']);

  /// Makes a checklist file from a set. It holds nothing that the user owns.
  Future<Checklist> checklistOf(
    String setId, {
    String? name,
    String author = '',
    String notes = '',
    int version = 1,
  }) async {
    final set = await _set(setId);
    final collection = await (db.select(
      db.collections,
    )..where((c) => c.id.equals(set.collectionId))).getSingle();
    final type = await this.type(collection.typeId);
    final known = {
      for (final field in type!.visibleThingFields)
        if (!field.isCalculated) field.key,
    };
    return Checklist(
      id: checklistIdOf(setId),
      version: version,
      name: name ?? set.name,
      author: author,
      notes: notes,
      typeId: type.id,
      source: set.source,
      entries: [
        for (final entry in await _entriesAsList(setId))
          ChecklistEntry(
            id: entry.id,
            label: entry.label,
            number: entry.number,
            variant: entry.variant,
            values: {
              for (final value in entry.values.entries)
                if (known.contains(value.key)) value.key: value.value,
            },
          ),
      ],
    );
  }

  Stream<List<EntryState>> watchEntries(String setId) => db
      .customSelect(
        'SELECT e.*, (SELECT count(*) FROM copies c JOIN things t '
        'ON t.id = c.thing_id WHERE t.id = e.thing_id AND t.alive '
        'AND c.alive) AS copies FROM set_entries e '
        'WHERE e.set_id = ? AND e.alive ORDER BY e.position, e.id',
        variables: [Variable(setId)],
        readsFrom: {db.setEntries, db.things, db.copies},
      )
      .watch()
      .map(
        (rows) => [
          for (final row in rows)
            EntryState(db.setEntries.map(row.data), row.read<int>('copies')),
        ],
      );

  /// The progress of each set.
  Stream<Map<String, SetProgress>> watchProgress() => db
      .customSelect(
        'SELECT e.set_id AS id, count(*) AS total, '
        'sum(EXISTS(SELECT 1 FROM copies c JOIN things t '
        'ON t.id = c.thing_id WHERE t.id = e.thing_id AND t.alive '
        'AND c.alive)) AS owned FROM set_entries e WHERE e.alive '
        'GROUP BY e.set_id',
        readsFrom: {db.setEntries, db.things, db.copies},
      )
      .watch()
      .map(
        (rows) => {
          for (final row in rows)
            row.read<String>('id'): SetProgress(
              row.read<int>('owned'),
              row.read<int>('total'),
            ),
        },
      );

  /// The field values that an entry gives to its thing.
  static Map<String, Object?> entryValues(TypeDef type, EntryRow entry) {
    final out = <String, Object?>{};
    final values = jsonDecode(entry.fieldValues) as Map<String, Object?>;
    for (final MapEntry(:key, :value) in values.entries) {
      final field = type.thingField(key);
      if (field == null || value == null || field.isCalculated) continue;
      final fits = field.convert(value);
      if (fits != null) out[key] = fits;
    }
    final title = type.thingField(type.title);
    if (title != null && out[title.key] == null && !title.isCalculated) {
      final label = title.convert(entry.label);
      if (label != null) out[title.key] = label;
    }
    return out;
  }

  Future<(EntryRow, SetRow, TypeDef)> _entry(String id) async {
    final entry = await (db.select(
      db.setEntries,
    )..where((e) => e.id.equals(id))).getSingle();
    final set = await _set(entry.setId);
    return (entry, set, (await typeOfCollection(set.collectionId))!);
  }

  Future<List<CopyRow>> copiesOf(String thingId) =>
      (db.select(db.copies)
            ..where((c) => c.thingId.equals(thingId) & c.alive)
            ..orderBy([(c) => OrderingTerm(expression: c.createdAt)]))
          .get();

  Future<ThingRow?> thing(String id) => (db.select(
    db.things,
  )..where((t) => t.id.equals(id) & t.alive)).getSingleOrNull();

  /// Marks an entry as owned: one tap makes the thing and one copy.
  Future<void> markEntry(String entryId) async {
    final (entry, set, type) = await _entry(entryId);
    final values = entryValues(type, entry);
    var target = entry.thingId == null ? null : await thing(entry.thingId!);
    target ??= (await duplicatesOf(set.collectionId, values)).firstOrNull;
    if (target != null && (await copiesOf(target.id)).isNotEmpty) {
      if (entry.thingId != target.id) {
        await store.write([
          Edit(RecordKind.entry, entryId, {'thing': target.id}),
        ]);
      }
      return;
    }
    final thingId = target?.id ?? await _derive([entryId, 'thing']);
    final copyId = await _derive([entryId, 'copy']);
    await store.write([
      if (target == null)
        Edit(RecordKind.thing, thingId, {
          ..._thingEdit(thingId, set.collectionId, values).fields,
          'wanted': false,
          deletedField: false,
        })
      else
        Edit(RecordKind.thing, thingId, {'wanted': false}),
      Edit(RecordKind.copy, copyId, {
        ..._copyEdit(copyId, thingId, const {}).fields,
        deletedField: false,
      }),
      Edit(RecordKind.entry, entryId, {'thing': thingId}),
    ]);
  }

  /// Removes the mark. If a copy has details, the caller must ask first and
  /// then call this again with [force].
  Future<UnmarkResult> unmarkEntry(String entryId, {bool force = false}) async {
    final (entry, _, _) = await _entry(entryId);
    final thingId = entry.thingId;
    if (thingId == null) return UnmarkResult.done;
    final copies = await copiesOf(thingId);
    if (!force && (copies.length > 1 || await _hasDetails(copies))) {
      return UnmarkResult.hasDetails;
    }
    final made = thingId == derivedId([entryId, 'thing']);
    final untouched = made && !await _thingHasDetails(thingId);
    await store.write([
      for (final copy in copies) Edit.delete(RecordKind.copy, copy.id),
      if (untouched) Edit.delete(RecordKind.thing, thingId),
    ]);
    return UnmarkResult.done;
  }

  Future<bool> _hasDetails(List<CopyRow> copies) async {
    for (final copy in copies) {
      final values = jsonDecode(copy.fieldValues) as Map<String, Object?>;
      if (copy.condition != null ||
          copy.paidMinor != null ||
          copy.acquired != null ||
          copy.locationId != null ||
          copy.notes.isNotEmpty ||
          values.isNotEmpty) {
        return true;
      }
      if (await _hasChildren(copy.id)) return true;
    }
    return false;
  }

  Future<bool> _hasChildren(String id) async =>
      (await db
              .customSelect(
                'SELECT 1 FROM records WHERE owner = ? AND alive '
                "AND kind != 'copy' LIMIT 1",
                variables: [Variable(id)],
              )
              .get())
          .isNotEmpty;

  Future<bool> _thingHasDetails(String id) async {
    if (await _hasChildren(id)) return true;
    // An edit after the first save means that the user worked on the thing.
    final rows = await db
        .customSelect(
          'SELECT 1 FROM changes WHERE record_id = ? '
          "AND (field LIKE 'v:%' OR field LIKE 'tag:%') "
          'AND old_value IS NOT new_value LIMIT 1',
          variables: [Variable(id)],
        )
        .get();
    return rows.isNotEmpty;
  }

  /// Connects the open entries of a new set with things that the user has.
  Future<void> _linkSet(String collectionId, String setId) async {
    final things =
        await (db.select(db.things)..where(
              (t) =>
                  t.collectionId.equals(collectionId) &
                  t.alive &
                  t.identityKey.isNotNull(),
            ))
            .get();
    await _link(collectionId, things, setId: setId);
  }

  /// Connects new things with the open entries of all sets.
  Future<void> linkThings(String collectionId, List<String> ids) async {
    if (ids.isEmpty) return;
    final wanted = ids.toSet();
    final things =
        await (db.select(db.things)..where(
              (t) =>
                  t.collectionId.equals(collectionId) &
                  t.identityKey.isNotNull(),
            ))
            .get();
    await _link(collectionId, [
      for (final thing in things)
        if (wanted.contains(thing.id)) thing,
    ]);
  }

  Future<void> _link(
    String collectionId,
    List<ThingRow> things, {
    String? setId,
  }) async {
    if (things.isEmpty) return;
    final byIdentity = {
      for (final thing in things.reversed) thing.identityKey!: thing.id,
    };
    final type = await typeOfCollection(collectionId);
    if (type == null) return;
    final rows = await db
        .customSelect(
          'SELECT e.* FROM set_entries e JOIN sets s ON s.id = e.set_id '
          'WHERE s.collection_id = ? AND s.alive AND e.alive '
          'AND (e.thing_id IS NULL OR e.thing_id NOT IN '
          '(SELECT id FROM things WHERE alive))'
          '${setId == null ? '' : ' AND s.id = ?'}',
          variables: [
            Variable(collectionId),
            if (setId != null) Variable(setId),
          ],
        )
        .get();
    final byLabel = <String, List<ThingRow>>{};
    for (final thing in things) {
      byLabel.putIfAbsent(foldText(thing.title), () => []).add(thing);
    }
    final edits = <Edit>[];
    for (final row in rows) {
      final entry = db.setEntries.map(row.data);
      final values = type.calculate(entryValues(type, entry));
      final thing =
          byIdentity[type.identityOf(values)] ??
          _withNumber(type, entry, values, byLabel[foldText(entry.label)]);
      if (thing != null) {
        edits.add(Edit(RecordKind.entry, entry.id, {'thing': thing}));
      }
    }
    await store.write(edits);
  }

  /// Finds the one item with the title and the number of an entry.
  ///
  /// A list that a person types has no other values, so the identity is not
  /// complete. Two items that fit give null, because the app does not guess.
  static String? _withNumber(
    TypeDef type,
    EntryRow entry,
    Map<String, Object?> values,
    List<ThingRow>? things,
  ) {
    final number = _plainNumber(entry.number);
    if (number.isEmpty || type.badge == null || things == null) return null;
    final fits = things.where((thing) {
      final own = jsonDecode(thing.fieldValues) as Map<String, Object?>;
      return _plainNumber(displayText(own[type.badge])) == number &&
          values.entries.every(
            (value) =>
                own[value.key] == null ||
                foldText(displayText(own[value.key])) ==
                    foldText(displayText(value.value)),
          );
    }).toList();
    return fits.length == 1 ? fits.single.id : null;
  }

  /// The card number `007/120` and the number `7` are the same.
  static String _plainNumber(String? text) =>
      foldText((text ?? '').split('/').first)
          .replaceFirst(RegExp('^0+(?=.)'), '');

  // -------------------------------------------------------------------------
  // Locations, loans, tags, values
  // -------------------------------------------------------------------------

  Future<String> addLocation(String name, {String? parent}) async {
    final id = newId();
    await store.write([
      Edit(RecordKind.location, id, {'name': name, 'parent': parent}),
    ]);
    return id;
  }

  /// Moves a location. Gives false if the move makes a loop.
  Future<bool> moveLocation(String id, String? parent) async {
    final rows = {
      for (final row in await db.select(db.locations).get()) row.id: row,
    };
    var at = parent;
    while (at != null) {
      if (at == id) return false;
      at = rows[at]?.parentId;
    }
    await store.write([
      // Save each place where the app broke a loop. Without this, the old
      // move comes back when the loop ends.
      for (final row in rows.values)
        if (row.freed && row.id != id)
          Edit(RecordKind.location, row.id, {'parent': null}),
      Edit(RecordKind.location, id, {'parent': parent}),
    ]);
    return true;
  }

  /// The names from the top level down to a location.
  static List<String> pathOf(String? id, Map<String, LocationRow> all) {
    final path = <String>[];
    var at = id;
    while (at != null && all[at] != null && path.length < 50) {
      path.insert(0, all[at]!.name);
      at = all[at]!.parentId;
    }
    return path;
  }

  Future<void> lend(
    String copyId, {
    required String borrower,
    required String date,
    String? due,
  }) => store.write([
    Edit(RecordKind.loan, newId(), {
      'owner': copyId,
      'borrower': borrower,
      'out': date,
      'due': due,
    }),
  ]);

  Future<void> addValue(
    String copyId,
    Money money, {
    required String date,
    String source = '',
  }) => store.write([
    Edit(RecordKind.value, newId(), {
      'owner': copyId,
      'money': money.toJson(),
      'date': date,
      'source': source,
    }),
  ]);

  /// Finds a tag by its name, or makes it. Two devices get the same tag.
  Future<String> tag(String name) async {
    final folded = foldText(name);
    for (final row in await (db.select(db.tags)..where((t) => t.alive)).get()) {
      if (foldText(row.name) == folded) return row.id;
    }
    final id = await _derive(['tag', folded]);
    await store.write([
      Edit(RecordKind.tag, id, {'name': name.trim(), deletedField: false}),
    ]);
    return id;
  }

  Future<void> setTag(Iterable<String> things, String tag, bool on) =>
      store.write([
        for (final id in things) Edit(RecordKind.thing, id, {'tag:$tag': on}),
      ]);

  Future<void> addPhoto(String ownerId, RecordKind owner, String hash) async {
    assert(owner == RecordKind.thing || owner == RecordKind.copy);
    final row = await db
        .customSelect(
          'SELECT coalesce(max(position), 0) AS p FROM photos '
          'WHERE owner_id = ?',
          variables: [Variable(ownerId)],
        )
        .getSingle();
    await store.write([
      Edit(RecordKind.photo, newId(), {
        'owner': ownerId,
        'hash': hash,
        'position': row.read<double>('p') + 1,
      }),
    ]);
  }

  // -------------------------------------------------------------------------
  // Trash and history
  // -------------------------------------------------------------------------

  /// The records that the user deleted directly.
  ///
  /// A record can be in something that is also deleted, for example a copy in a
  /// deleted collection. A restore of the record brings that back too, and
  /// `also` has its names.
  Selectable<
    ({String id, RecordKind kind, String title, DateTime at, List<String> also})
  >
  trash() => db
      .customSelect(
        'SELECT k.id AS id, k.kind AS kind, d.stamp AS stamp, '
        'coalesce(t.title, c.name, s.name, l.name, y.name, g.name, '
        '(SELECT o.title FROM copies p JOIN things o ON o.id = p.thing_id '
        "WHERE p.id = k.id), '') AS title, "
        '(WITH RECURSIVE above(id, owner, alive) AS ('
        'SELECT r.id, r.owner, r.alive FROM records r WHERE r.id = k.owner '
        'UNION SELECT r.id, r.owner, r.alive FROM records r '
        'JOIN above a ON r.id = a.owner) '
        "SELECT group_concat(coalesce(t.title, c.name, s.name, ''), char(31)) "
        'FROM above a LEFT JOIN things t ON t.id = a.id '
        'LEFT JOIN collections c ON c.id = a.id '
        'LEFT JOIN sets s ON s.id = a.id WHERE NOT a.alive) AS also '
        'FROM records k JOIN registers d '
        "ON d.record_id = k.id AND d.field = '_deleted' "
        'LEFT JOIN things t ON t.id = k.id '
        'LEFT JOIN collections c ON c.id = k.id '
        'LEFT JOIN sets s ON s.id = k.id '
        'LEFT JOIN locations l ON l.id = k.id '
        'LEFT JOIN types y ON y.id = k.id '
        'LEFT JOIN tags g ON g.id = k.id '
        'LEFT JOIN records o ON o.id = k.owner '
        'WHERE NOT k.alive AND coalesce(o.alive, 1) ORDER BY d.stamp DESC',
        readsFrom: {db.records, db.registers, db.things, db.collections},
      )
      .map(
        (row) => (
          id: row.read<String>('id'),
          kind: RecordKind.of(row.read<String>('kind'))!,
          title: row.read<String>('title'),
          also:
              row
                  .read<String?>('also')
                  ?.split('\x1f')
                  .where((name) => name.isNotEmpty)
                  .toList() ??
              const [],
          at: DateTime.fromMillisecondsSinceEpoch(
            int.parse(row.read<String>('stamp').substring(0, 12), radix: 16),
          ),
        ),
      );

  /// Puts an old value from the history back.
  Future<void> undo(ChangeRow change) async {
    if (change.field == '*') return;
    final kind = RecordKind.of(change.kind);
    if (kind == null) return;
    final text = change.lost ? change.newValue : change.oldValue;
    await store.write([
      Edit(kind, change.recordId, {
        change.field: text == null ? null : jsonDecode(text),
      }),
    ]);
  }
}
