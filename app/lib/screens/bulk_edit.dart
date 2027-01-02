import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/scope.dart';
import 'export_screen.dart';
import 'filter_sheet.dart';

/// Changes many items at once. Gives true if the selection can end.
Future<bool> editMany(
  BuildContext context, {
  required String collectionId,
  required TypeDef type,
  required Set<String> ids,
}) async {
  final t = context.t;
  final work = _Bulk(context, collectionId, type, ids);
  final action = await choose<Future<bool> Function()>(
    context,
    title: t.selected(n: ids.length),
    choices: [
      Choice(work.field, t.changeField, icon: Icons.edit_outlined),
      Choice(work.addTag, t.addTag, icon: Icons.label_outline),
      Choice(work.removeTag, t.removeTag, icon: Icons.label_off_outlined),
      Choice(work.location, t.setLocation, icon: Icons.shelves),
      Choice(work.condition, t.setCondition, icon: Icons.verified_outlined),
      Choice(work.export, t.export, icon: Icons.ios_share),
      Choice(work.delete, t.delete, icon: Icons.delete_outline),
    ],
  );
  if (action == null || !context.mounted) return false;
  var done = false;
  await tryTo(context, () async => done = await action());
  return done;
}

class _Bulk {
  _Bulk(this.context, this.collectionId, this.type, this.ids);
  final BuildContext context;
  final String collectionId;
  final TypeDef type;
  final Set<String> ids;

  Library get _library => context.library;

  Future<bool> field() async {
    final t = context.t;
    final picked = await choose<(FieldDef, bool)>(
      context,
      title: t.selectField,
      choices: [
        for (final field in type.visibleThingFields)
          if (!field.isCalculated) Choice((field, false), field.label),
        for (final field in type.visibleCopyFields)
          if (!field.isCalculated)
            Choice((field, true), field.label, detail: t.ofTheCopy),
      ],
    );
    if (picked == null || !context.mounted) return false;
    final (field, onCopy) = picked;
    final result = await askField(
      context,
      field,
      collectionId: collectionId,
      onCopy: onCopy,
      mayBeEmpty: !field.required && (onCopy || field.key != type.title),
    );
    if (result == null) return false;
    return _write(field.label, 'v:${field.key}', result.$1, onCopy: onCopy);
  }

  /// Writes one value to all items. It asks before it makes them empty, and it
  /// gives a way back.
  Future<bool> _write(
    String label,
    String field,
    Object? value, {
    bool onCopy = true,
  }) async {
    if (!context.mounted) return false;
    final t = context.t;
    final store = _library.store;
    if (value == null) {
      final yes = await confirm(
        context,
        title: t.emptyMany(field: label, n: ids.length),
        yes: t.makeEmpty,
      );
      if (!yes || !context.mounted) return false;
    }
    final kind = onCopy ? RecordKind.copy : RecordKind.thing;
    final records = onCopy ? await _copies() : ids.toList();
    final before = await _valuesOf(records, field);
    await store.write([
      for (final id in records) Edit(kind, id, {field: value}),
    ]);
    if (context.mounted) {
      tell(
        context,
        t.changedMany(n: ids.length),
        action: t.undo,
        onAction: () => store.write([
          for (final id in records) Edit(kind, id, {field: before[id]}),
        ]),
      );
    }
    return true;
  }

  Future<Map<String, Object?>> _valuesOf(
    List<String> records,
    String field,
  ) async {
    final rows = await _library.db
        .customSelect(
          'SELECT record_id, value FROM registers WHERE field = ? '
          'AND record_id IN (SELECT value FROM json_each(?))',
          variables: [Variable(field), Variable(jsonEncode(records))],
        )
        .get();
    return {
      for (final row in rows)
        row.read<String>('record_id'): jsonDecode(row.read<String>('value')),
    };
  }

  bool _changed() {
    if (context.mounted) tell(context, context.t.changedMany(n: ids.length));
    return true;
  }

  Future<List<String>> _copies() async {
    final rows = await _library.db
        .customSelect(
          'SELECT id FROM copies WHERE alive AND thing_id IN '
          '(SELECT value FROM json_each(?))',
          variables: [Variable('["${ids.join('","')}"]')],
        )
        .get();
    return [for (final row in rows) row.read<String>('id')];
  }

  Future<bool> addTag() async {
    final tags = await _library.watchTags().first;
    if (!context.mounted) return false;
    final name = await askText(
      context,
      title: context.t.addTag,
      label: context.t.tag,
      yes: context.t.add,
      suggestions: tags.map((tag) => tag.name),
    );
    if (name == null) return false;
    await _library.setTag(ids, await _library.tag(name), true);
    return _changed();
  }

  Future<bool> removeTag() async {
    final tags = await _library.watchTags().first;
    if (!context.mounted) return false;
    final tag = await choose<String>(
      context,
      title: context.t.removeTag,
      text: tags.isEmpty ? context.t.noTags : null,
      choices: [for (final tag in tags) Choice(tag.id, tag.name)],
    );
    if (tag == null) return false;
    await _library.setTag(ids, tag, false);
    return _changed();
  }

  Future<bool> location() async {
    final picked = await askLocation(context);
    if (picked == null) return false;
    if (!context.mounted) return false;
    return _write(context.t.location, 'location', picked.$1);
  }

  Future<bool> condition() async {
    final picked = await askCondition(context, type, null);
    if (picked == null) return false;
    if (!context.mounted) return false;
    return _write(context.t.condition, 'condition', picked.$1);
  }

  Future<bool> export() async {
    await exportThings(
      context,
      title: type.name,
      collectionId: collectionId,
      ids: ids.toList(),
    );
    return false;
  }

  Future<bool> delete() async {
    final t = context.t;
    final yes = await confirm(
      context,
      title: t.deleteMany(n: ids.length),
      text: t.deleteHelp,
      yes: t.delete,
    );
    if (!yes) return false;
    await _library.store.write([
      for (final id in ids) Edit.delete(RecordKind.thing, id),
    ]);
    return true;
  }
}

/// Asks for a location, and can make a new one. A record with null means that
/// the user wants no location.
Future<(String?,)?> askLocation(BuildContext context, {String? now}) async {
  final library = context.library;
  final all = await library.locations();
  if (!context.mounted) return null;
  final t = context.t;
  final picked = await choose<(String?, bool)>(
    context,
    title: t.location,
    choices: [
      Choice((null, false), t.noLocation, on: now == null),
      Choice((null, true), t.newLocation, icon: Icons.add),
      for (final (id, path) in pathsOf(all))
        Choice((id, false), path, on: id == now),
    ],
  );
  if (picked == null) return null;
  if (!picked.$2) return (picked.$1,);
  if (!context.mounted) return null;
  final name = await askText(context, title: t.newLocation, label: t.name);
  return name == null ? null : (await library.addLocation(name),);
}

Future<(String?,)?> askCondition(
  BuildContext context,
  TypeDef type,
  String? now,
) async {
  final t = context.t;
  if (type.conditions.isEmpty) {
    final text = await askText(
      context,
      title: t.condition,
      initial: now ?? '',
      mayBeEmpty: true,
    );
    return text == null ? null : (text.isEmpty ? null : text,);
  }
  return choose<(String?,)>(
    context,
    title: t.condition,
    choices: [
      Choice((null,), t.notSet, on: now == null),
      for (final each in type.conditions)
        Choice((each,), each, on: each == now),
    ],
  );
}
