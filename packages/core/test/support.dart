import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:kabinett_core/kabinett_core.dart';

const cardTypeId = '11111111-1111-4111-8111-111111111111';

/// A valid type file that a test can change.
Map<String, Object?> typeJson() => jsonDecode('''
{
  "formatVersion": 1,
  "id": "$cardTypeId",
  "version": 1,
  "name": "Test cards",
  "author": "",
  "icon": "cards",
  "thingFields": [
    {"key": "name", "label": "Name", "kind": "text", "required": true},
    {"key": "set_name", "label": "Set", "kind": "text"},
    {"key": "number", "label": "Number", "kind": "text"},
    {"key": "variant", "label": "Variant", "kind": "choice", "options": ["Normal", "Holo"]},
    {"key": "language", "label": "Language", "kind": "text"},
    {"key": "power", "label": "Power", "kind": "number", "min": 0, "max": 999},
    {"key": "double", "label": "Double", "kind": "calculated", "formula": "power * 2"}
  ],
  "copyFields": [
    {"key": "grade", "label": "Grade", "kind": "number"}
  ],
  "conditions": ["Mint", "Played"],
  "card": {"title": "name", "subtitle": "set_name", "badge": "number", "shape": "card"},
  "carryOver": ["set_name", "language"],
  "identity": ["set_name", "number", "variant", "language"],
  "lookup": null
}
''') as Map<String, Object?>;

TypeDef cardType() => TypeDef.fromJson(typeJson());

/// A type with more hidden fields than a file can have. A field that the user
/// sees needs two of them.
TypeDef manyHiddenFields() {
  final type = cardType();
  FieldDef old(String key, [String? formula]) => FieldDef(
    key: key,
    label: key,
    kind: formula == null ? FieldKind.number : FieldKind.calculated,
    formula: formula,
    hidden: true,
  );
  return type.copyWith(
    thingFields: [
      ...type.thingFields,
      old('old_a'),
      old('old_b', 'old_a + 1'),
      old('sum', 'old_b').copyWith(hidden: false),
      old('used'),
      for (var i = 0; i < 70; i++) old('gone_$i'),
    ],
    copyFields: [
      ...type.copyFields,
      for (var i = 0; i < 70; i++) old('copy_gone_$i'),
    ],
    identity: [...type.identity, 'used'],
  );
}

/// A wall clock that a test moves by hand.
class TestWall {
  TestWall([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 29);

  DateTime now;

  DateTime call() => now;

  void advance([Duration by = const Duration(seconds: 1)]) => now = now.add(by);
}

Future<Store> openStore([TestWall? wall]) {
  // Each store in a test has its own database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return Store.open(
    KabinettDatabase(NativeDatabase.memory()),
    wall: (wall ?? TestWall()).call,
  );
}

/// Copies all that [from] knows into [to], like a sync does.
Future<MergeResult> pass(Store from, Store to, {int after = 0}) async {
  final batch = await from.readSince(after, limit: 1 << 30);
  return to.merge(batch.patches, batch.purges, origin: from.deviceId);
}

/// Saves the card type and one collection. Gives the id of the collection.
Future<String> addCollection(Store store) async {
  final id = newId();
  await store.write([
    Store.typeEdit(cardType()),
    Edit(RecordKind.collection, id, {'type': cardTypeId, 'name': 'Cards'}),
  ]);
  return id;
}

Future<String> addThing(
  Store store,
  String collection,
  Map<String, Object?> values,
) async {
  final id = newId();
  await store.write([
    Edit(RecordKind.thing, id, {
      'owner': collection,
      for (final entry in values.entries) 'v:${entry.key}': entry.value,
    }),
  ]);
  return id;
}

Future<String> addCopy(Store store, String thing) async {
  final id = newId();
  await store.write([
    Edit(RecordKind.copy, id, {'owner': thing}),
  ]);
  return id;
}

Future<ThingRow?> thingRow(Store store, String id) => (store.db.select(
  store.db.things,
)..where((t) => t.id.equals(id))).getSingleOrNull();
