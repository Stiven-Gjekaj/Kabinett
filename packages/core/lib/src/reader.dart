import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A file is not valid. The message names the problem for the user.
class InvalidFileException implements Exception {
  const InvalidFileException(this.message, {this.path = ''});

  final String message;

  /// The place in the file, for example `thingFields[2].key`.
  final String path;

  @override
  String toString() => path.isEmpty ? message : '$path: $message';
}

/// Reads the JSON of a stranger and refuses each thing that is not expected.
class ObjectReader {
  ObjectReader(Object? json, this.path) : _json = _asMap(json, path);

  static Map<String, Object?> _asMap(Object? json, String path) {
    if (json is Map<String, Object?>) return json;
    throw InvalidFileException('This must be an object', path: path);
  }

  final Map<String, Object?> _json;
  final String path;
  final _used = <String>{};

  String at(String key) => path.isEmpty ? key : '$path.$key';

  Never fail(String key, String message) =>
      throw InvalidFileException(message, path: at(key));

  Object? raw(String key) {
    _used.add(key);
    return _json[key];
  }

  bool has(String key) => _json[key] != null;

  Iterable<String> get keys => _json.keys;

  String text(String key, {int max = 200, bool required = true}) =>
      optionalText(key, max: max, notEmpty: required) ??
      (required ? fail(key, 'This is missing') : '');

  String? optionalText(String key, {int max = 200, bool notEmpty = false}) {
    final value = raw(key);
    if (value == null) return null;
    if (value is! String) fail(key, 'This must be text');
    if (value.length > max) {
      fail(key, 'This text is longer than $max characters');
    }
    if (notEmpty && value.trim().isEmpty) fail(key, 'This is empty');
    return value;
  }

  int integer(String key, {int min = 0, int max = 1 << 31, int? orElse}) {
    final value = raw(key);
    if (value == null && orElse != null) return orElse;
    if (value is! int) fail(key, 'This must be a whole number');
    if (value < min || value > max) {
      fail(key, 'This number must be between $min and $max');
    }
    return value;
  }

  num? number(String key) {
    final value = raw(key);
    if (value == null) return null;
    if (value is! num || !value.isFinite) fail(key, 'This must be a number');
    return value;
  }

  bool flag(String key) {
    final value = raw(key);
    if (value == null) return false;
    if (value is! bool) fail(key, 'This must be true or false');
    return value;
  }

  List<Object?> list(String key, {required int max}) {
    final value = raw(key);
    if (value == null) return const [];
    if (value is! List<Object?>) fail(key, 'This must be a list');
    if (value.length > max) fail(key, 'This list has more than $max entries');
    return value;
  }

  List<String> texts(String key, {required int max, int maxLength = 100}) {
    final values = list(key, max: max);
    final out = <String>[];
    for (final value in values) {
      if (value is! String || value.trim().isEmpty) {
        fail(key, 'Each entry must be text');
      }
      if (value.length > maxLength) {
        fail(key, 'An entry is longer than $maxLength characters');
      }
      if (out.contains(value)) fail(key, '"$value" is there two times');
      out.add(value);
    }
    return out;
  }

  /// Refuses each key that no other call asked for.
  void finish() {
    for (final key in _json.keys) {
      if (!_used.contains(key)) {
        fail(
          key.length > 60 ? '${key.substring(0, 60)}...' : key,
          'This version of the app does not know this entry',
        );
      }
    }
  }
}

/// Decodes [text] as JSON, but only up to [maxBytes] and [maxDepth].
Object? decodeUntrusted(
  String text, {
  required int maxBytes,
  int maxDepth = 16,
}) {
  if (text.length > maxBytes) {
    throw InvalidFileException(
      'The file is larger than ${maxBytes ~/ 1024} KB',
    );
  }
  var depth = 0;
  var inText = false;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (inText) {
      if (unit == 0x5c) {
        i++;
      } else if (unit == 0x22) {
        inText = false;
      }
    } else if (unit == 0x22) {
      inText = true;
    } else if (unit == 0x7b || unit == 0x5b) {
      if (++depth > maxDepth) {
        throw const InvalidFileException('The file has too many levels');
      }
    } else if (unit == 0x7d || unit == 0x5d) {
      depth--;
    }
  }
  try {
    return jsonDecode(text);
  } on FormatException {
    throw const InvalidFileException('The file is not correct JSON');
  }
}

/// Unpacks gzip data, and stops when the result has more than [limit] bytes. A
/// small file can hide data that fills the memory.
///
/// Throws a [FormatException] if the data is damaged.
Uint8List gunzip(Uint8List packed, int limit) {
  final out = BytesBuilder(copy: false);
  final sink = gzip.decoder.startChunkedConversion(_LimitSink(out, limit));
  const step = 1 << 14;
  for (var at = 0; at < packed.length; at += step) {
    final end = at + step < packed.length ? at + step : packed.length;
    sink.add(Uint8List.sublistView(packed, at, end));
  }
  sink.close();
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
