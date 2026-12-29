import 'dart:convert';

import 'field.dart';
import 'ids.dart';
import 'reader.dart';

const checklistFormatVersion = 1;
const maxChecklistBytes = 12 * 1024 * 1024;
const maxChecklistEntries = 20000;

/// One slot of a checklist.
class ChecklistEntry {
  const ChecklistEntry({
    required this.id,
    required this.label,
    this.number,
    this.variant,
    this.values = const {},
  });

  factory ChecklistEntry.fromJson(Object? json, String path) {
    final reader = ObjectReader(json, path);
    final id = reader.text('id');
    if (!isId(id)) reader.fail('id', 'This is not a correct id');
    final values = <String, Object?>{};
    final raw = reader.raw('values');
    if (raw != null) {
      final inner = ObjectReader(raw, reader.at('values'));
      if (inner.keys.length > 60) {
        reader.fail('values', 'This has too many entries');
      }
      for (final key in inner.keys) {
        if (!isFieldKey(key)) inner.fail(key, 'This is not a correct key');
        values[key] = _checkValue(inner.raw(key), inner.at(key));
      }
    }
    final entry = ChecklistEntry(
      id: id,
      label: reader.text('label', max: 300),
      number: reader.optionalText('number', max: 40),
      variant: reader.optionalText('variant', max: 100),
      values: values,
    );
    reader.finish();
    return entry;
  }

  static Object? _checkValue(Object? value, String path) {
    if (value is bool || (value is num && value.isFinite)) return value;
    if (value is String && value.length <= 2000) return value;
    if (value is List<Object?> &&
        value.length <= maxOptions &&
        value.every((e) => e is String && e.length <= 200)) {
      return value;
    }
    throw InvalidFileException('This value is not permitted', path: path);
  }

  final String id;
  final String label;
  final String? number;
  final String? variant;
  final Map<String, Object?> values;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    if (number != null) 'number': number,
    if (variant != null) 'variant': variant,
    if (values.isNotEmpty) 'values': values,
  };

  bool sameContentAs(ChecklistEntry other) =>
      jsonEncode(toJson()) == jsonEncode(other.toJson());
}

/// A list of entries that anyone can share. It never says what a person owns.
class Checklist {
  const Checklist({
    required this.id,
    required this.version,
    required this.name,
    this.author = '',
    this.notes = '',
    required this.typeId,
    this.source,
    required this.entries,
  });

  factory Checklist.parse(String text) => Checklist.fromJson(
    decodeUntrusted(text, maxBytes: maxChecklistBytes, maxDepth: 6),
  );

  factory Checklist.fromJson(Object? json) {
    final reader = ObjectReader(json, '');
    if (reader.integer('checklistVersion', min: 1) > checklistFormatVersion) {
      reader.fail(
        'checklistVersion',
        'This checklist needs a newer version of the app',
      );
    }
    final id = reader.text('id');
    if (!isId(id)) reader.fail('id', 'This is not a correct id');
    final typeId = reader.text('typeId');
    if (!isId(typeId)) reader.fail('typeId', 'This is not a correct id');
    final entries = <ChecklistEntry>[];
    final ids = <String>{};
    for (final (i, raw)
        in reader.list('entries', max: maxChecklistEntries).indexed) {
      final entry = ChecklistEntry.fromJson(raw, 'entries[$i]');
      if (!ids.add(entry.id)) {
        throw InvalidFileException(
          'This id is there two times',
          path: 'entries[$i].id',
        );
      }
      entries.add(entry);
    }
    if (entries.isEmpty) reader.fail('entries', 'The checklist is empty');
    final list = Checklist(
      id: id,
      version: reader.integer('version', min: 1, max: 1000000),
      name: reader.text('name', max: 200),
      author: reader.optionalText('author', max: 60) ?? '',
      notes: reader.optionalText('notes', max: 2000) ?? '',
      typeId: typeId,
      source: reader.optionalText('source', max: 60),
      entries: entries,
    );
    reader.finish();
    return list;
  }

  final String id;
  final int version;
  final String name;
  final String author;
  final String notes;
  final String typeId;

  /// The lookup source of the entries. The gallery refuses such a checklist,
  /// because some sources forbid a new publication of their data.
  final String? source;
  final List<ChecklistEntry> entries;

  Map<String, Object?> toJson() => {
    'checklistVersion': checklistFormatVersion,
    'id': id,
    'version': version,
    'name': name,
    'author': author,
    if (notes.isNotEmpty) 'notes': notes,
    'typeId': typeId,
    if (source != null) 'source': source,
    'entries': [for (final entry in entries) entry.toJson()],
  };

  String toFileText() =>
      '${const JsonEncoder.withIndent('  ').convert(toJson())}\n';
}

/// What a newer version of a checklist changes.
class ChecklistChanges {
  ChecklistChanges(Iterable<ChecklistEntry> before, Checklist after) {
    final old = {for (final entry in before) entry.id: entry};
    for (final entry in after.entries) {
      final previous = old.remove(entry.id);
      if (previous == null) {
        added.add(entry);
      } else if (!previous.sameContentAs(entry)) {
        changed.add(entry);
      }
    }
    removed.addAll(old.values);
  }

  final added = <ChecklistEntry>[];
  final changed = <ChecklistEntry>[];
  final removed = <ChecklistEntry>[];

  bool get isEmpty => added.isEmpty && changed.isEmpty && removed.isEmpty;
}
