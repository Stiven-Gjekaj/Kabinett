import 'clock.dart';
import 'database.dart';
import 'ids.dart';
import 'reader.dart';
import 'store.dart';

/// The longest text of one value.
///
/// Version 1.0.0 saved a note of each length, so a backup can hold more than a
/// person types. A message between two devices must have room for this text.
const maxFieldText = 2 * 1000 * 1000;
const _maxParts = 5000;

final _fieldName = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_:-]{0,99}$');

/// Writes a record for a file or for a linked device.
Map<String, Object?> patchToJson(RecordPatch patch) => {
  'id': patch.id,
  'kind': patch.kind.name,
  'fields': {
    for (final MapEntry(:key, :value) in patch.fields.entries)
      key: [value.value, '${value.stamp}'],
  },
};

/// Reads a record from a file or from a linked device.
///
/// It accepts a value of each kind, because the tables for the screens check
/// the kind again. It refuses each thing that can harm the database.
RecordPatch patchFromJson(Object? json, String path) {
  if (json is! Map<String, Object?>) {
    throw InvalidFileException('A record must be an object', path: path);
  }
  final id = readId(json['id'], path);
  final name = json['kind'];
  final kind = name is String ? RecordKind.of(name) : null;
  if (kind == null) {
    throw InvalidFileException(
      'This version of the app does not know this kind of record',
      path: path,
    );
  }
  final raw = json['fields'];
  if (raw is! Map<String, Object?> || raw.length > _maxParts) {
    throw InvalidFileException('The fields are not correct', path: path);
  }
  final fields = <String, Stamped>{};
  for (final MapEntry(:key, :value) in raw.entries) {
    if (!_fieldName.hasMatch(key) || value is! List || value.length != 2) {
      throw InvalidFileException('A field is not correct', path: path);
    }
    checkValue(value[0], path);
    if (key == 'owner' && value[0] != null) readId(value[0], path);
    fields[key] = (value: value[0], stamp: readStamp(value[1], path));
  }
  return RecordPatch(id, kind, fields);
}

String readId(Object? json, String path) {
  if (json is String && isId(json)) return json;
  throw InvalidFileException('An id is not correct', path: path);
}

Stamp readStamp(Object? json, String path) {
  if (json is String) {
    try {
      return Stamp.parse(json);
    } on FormatException {
      // The same message as for each other kind of value.
    }
  }
  throw InvalidFileException('A time stamp is not correct', path: path);
}

PurgeMark purgeFromJson(Object? json, String path) {
  if (json is! List || json.length != 2) {
    throw InvalidFileException('A deletion marker is not correct', path: path);
  }
  return PurgeMark(readId(json[0], path), readStamp(json[1], path));
}

/// Refuses a value that a file or a linked device cannot hold.
void checkValue(Object? value, String path) {
  var parts = 0;
  var text = 0;
  void visit(Object? value) {
    if (++parts > _maxParts || text > maxFieldText) {
      throw InvalidFileException('A value is too large', path: path);
    }
    switch (value) {
      case final String s:
        text += s.length;
      case final List<Object?> list:
        list.forEach(visit);
      case final Map<String, Object?> map:
        for (final entry in map.entries) {
          text += entry.key.length;
          visit(entry.value);
        }
      case final double number when !number.isFinite:
        throw InvalidFileException('A number is not correct', path: path);
    }
  }

  visit(value);
  if (text > maxFieldText) {
    throw InvalidFileException('A value is too large', path: path);
  }
}
