import 'dart:math' as math;

import 'expression.dart';
import 'reader.dart';
import 'text.dart';

enum FieldKind {
  text('text'),
  longText('long_text'),
  number('number'),
  yesNo('yes_no'),
  date('date'),
  choice('choice'),
  multiChoice('multi_choice'),
  link('link'),
  rating('rating'),
  calculated('calculated');

  const FieldKind(this.id);

  final String id;

  static FieldKind? of(String id) {
    for (final kind in values) {
      if (kind.id == id) return kind;
    }
    return null;
  }
}

final _keyPattern = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
final _datePattern = RegExp(r'^(\d{4})(?:-(\d{2})(?:-(\d{2}))?)?$');

const maxOptions = 300;
const maxValueText = 1000;
const maxLongText = 20000;
const maxRating = 5;

bool isFieldKey(String text) => _keyPattern.hasMatch(text);

/// Reads a year, a year with a month, or a full date.
String? parseDate(String text) {
  final match = _datePattern.firstMatch(text.trim());
  if (match == null) return null;
  if (match[2] == null) return match[0];
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  if (month < 1 || month > 12) return null;
  if (match[3] == null) return match[0];
  final day = int.parse(match[3]!);
  if (day < 1 || day > DateTime.utc(year, month + 1, 0).day) return null;
  return match[0];
}

/// One field of a type.
class FieldDef {
  const FieldDef({
    required this.key,
    required this.label,
    required this.kind,
    this.required = false,
    this.hidden = false,
    this.unit,
    this.min,
    this.max,
    this.options = const [],
    this.formula,
    this.help,
  });

  factory FieldDef.fromJson(Object? json, String path) {
    final reader = ObjectReader(json, path);
    final key = reader.text('key', max: 40);
    if (!isFieldKey(key)) {
      reader.fail('key', 'Use small letters, numbers, and "_" only');
    }
    final label = reader.text('label', max: 60);
    final kindId = reader.text('kind', max: 20);
    final kind = FieldKind.of(kindId);
    if (kind == null) reader.fail('kind', 'There is no field kind "$kindId"');
    final isNumber = kind == FieldKind.number;
    final hasUnit = isNumber || kind == FieldKind.calculated;
    final unit = hasUnit ? reader.optionalText('unit', max: 12) : null;
    final min = isNumber ? reader.number('min') : null;
    final max = isNumber ? reader.number('max') : null;
    if (min != null && max != null && min > max) {
      reader.fail('min', 'The smallest number is more than the largest');
    }
    var options = const <String>[];
    if (kind == FieldKind.choice || kind == FieldKind.multiChoice) {
      options = reader.texts('options', max: maxOptions);
      if (options.isEmpty) reader.fail('options', 'A choice needs options');
    }
    String? formula;
    if (kind == FieldKind.calculated) {
      formula = reader.text('formula', max: maxExpressionLength);
      try {
        Expression.parse(formula);
      } on ExpressionException catch (error) {
        reader.fail('formula', error.message);
      }
    }
    final field = FieldDef(
      key: key,
      label: label,
      kind: kind,
      required: reader.flag('required'),
      hidden: reader.flag('hidden'),
      unit: unit,
      min: min,
      max: max,
      options: options,
      formula: formula,
      help: reader.optionalText('help'),
    );
    reader.finish();
    return field;
  }

  final String key;
  final String label;
  final FieldKind kind;
  final bool required;

  /// A field that the user removed. The app keeps its values.
  final bool hidden;
  final String? unit;
  final num? min;
  final num? max;
  final List<String> options;
  final String? formula;
  final String? help;

  bool get isCalculated => kind == FieldKind.calculated;

  FieldDef copyWith({
    String? key,
    String? label,
    FieldKind? kind,
    bool? required,
    bool? hidden,
    String? Function()? unit,
    num? Function()? min,
    num? Function()? max,
    List<String>? options,
    String? Function()? formula,
    String? Function()? help,
  }) => FieldDef(
    key: key ?? this.key,
    label: label ?? this.label,
    kind: kind ?? this.kind,
    required: required ?? this.required,
    hidden: hidden ?? this.hidden,
    unit: unit == null ? this.unit : unit(),
    min: min == null ? this.min : min(),
    max: max == null ? this.max : max(),
    options: options ?? this.options,
    formula: formula == null ? this.formula : formula(),
    help: help == null ? this.help : help(),
  );

  Map<String, Object?> toJson() {
    final isNumber = kind == FieldKind.number;
    final isChoice = kind == FieldKind.choice || kind == FieldKind.multiChoice;
    return {
      'key': key,
      'label': label,
      'kind': kind.id,
      if (required) 'required': true,
      if (hidden) 'hidden': true,
      if (unit != null && (isNumber || isCalculated)) 'unit': unit,
      if (min != null && isNumber) 'min': min,
      if (max != null && isNumber) 'max': max,
      if (isChoice) 'options': options,
      if (formula != null && isCalculated) 'formula': formula,
      if (help != null) 'help': help,
    };
  }

  /// Tells why [value] does not fit this field. Null means that it fits.
  String? problemWith(Object? value) {
    if (value == null) return null;
    switch (kind) {
      case FieldKind.text || FieldKind.longText:
        final limit = kind == FieldKind.text ? maxValueText : maxLongText;
        if (value is! String) return 'This must be text';
        return value.length > limit ? 'This text is too long' : null;
      case FieldKind.number:
        if (value is! num || !value.isFinite) return 'This must be a number';
        if (min != null && value < min!) return 'The smallest number is $min';
        if (max != null && value > max!) return 'The largest number is $max';
        return null;
      case FieldKind.yesNo:
        return value is bool ? null : 'This must be yes or no';
      case FieldKind.date:
        return value is String && parseDate(value) == value
            ? null
            : 'Write a date as 1999, 1999-01, or 1999-01-09';
      case FieldKind.choice:
        return options.contains(value) ? null : 'This is not in the list';
      case FieldKind.multiChoice:
        return value is List<Object?> && value.every(options.contains)
            ? null
            : 'An entry is not in the list';
      case FieldKind.link:
        if (value is String && value.length > maxLongText) {
          return 'This text is too long';
        }
        final uri = value is String ? Uri.tryParse(value) : null;
        return uri != null &&
                (uri.isScheme('https') || uri.isScheme('http')) &&
                uri.host.isNotEmpty
            ? null
            : 'A link starts with https://';
      case FieldKind.rating:
        return value is int && value >= 1 && value <= maxRating
            ? null
            : 'A rating is between 1 and $maxRating';
      case FieldKind.calculated:
        return 'The app calculates this value';
    }
  }

  /// Changes [value] to the kind of this field. Null means that it cannot.
  ///
  /// The caller keeps the original of a value that does not convert.
  Object? convert(Object value) {
    if (problemWith(value) == null) return value;
    final text = displayText(value).trim();
    final Object? result = switch (kind) {
      FieldKind.text || FieldKind.longText || FieldKind.link => text,
      FieldKind.number => _readNumber(text),
      FieldKind.yesNo => switch (foldText(text)) {
        'yes' || 'true' || '1' || 'y' || 'x' => true,
        'no' || 'false' || '0' || 'n' => false,
        _ => null,
      },
      FieldKind.date => _readDate(text),
      FieldKind.choice => _option(text),
      FieldKind.multiChoice => _optionList(value, text),
      FieldKind.rating => _readNumber(text)?.round(),
      FieldKind.calculated => null,
    };
    return result == null || problemWith(result) != null ? null : result;
  }

  num? _readNumber(String text) {
    var plain = text;
    final suffix = unit;
    if (suffix != null && plain.endsWith(suffix)) {
      plain = plain.substring(0, plain.length - suffix.length).trim();
    }
    if (RegExp(r'^-?\d+,\d{1,2}$').hasMatch(plain)) {
      plain = plain.replaceFirst(',', '.');
    }
    // The parser also reads "NaN", "Infinity", and "0x10".
    final number = plain.contains('x') || plain.contains('X')
        ? null
        : num.tryParse(plain);
    return number != null && number.isFinite ? number : null;
  }

  String? _readDate(String text) {
    final direct = parseDate(text);
    if (direct != null) return direct;
    final match = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})')
        .firstMatch(text);
    if (match != null) {
      return parseDate(
        '${match[1]}-${match[2]!.padLeft(2, '0')}-${match[3]!.padLeft(2, '0')}',
      );
    }
    return _readMonthName(text);
  }

  /// Reads "September 12, 2013", "12 Sep 2013", and "Sep 2013".
  static String? _readMonthName(String text) {
    final match = RegExp(
      r'^(?:(\d{1,2})(?:st|nd|rd|th)?\s+)?([a-z]{3,9})\.?'
      r'(?:\s+(\d{1,2})(?:st|nd|rd|th)?)?,?\s+(\d{4})$',
    ).firstMatch(text.toLowerCase());
    if (match == null || (match[1] != null && match[3] != null)) return null;
    const names = [
      'january', 'february', 'march', 'april', 'may', 'june', 'july', //
      'august', 'september', 'october', 'november', 'december',
    ];
    final month = names.indexWhere((name) => name.startsWith(match[2]!)) + 1;
    if (month == 0) return null;
    final day = match[1] ?? match[3];
    return parseDate(
      [match[4]!, '$month'.padLeft(2, '0'), ?day?.padLeft(2, '0')].join('-'),
    );
  }

  String? _option(String text) {
    final folded = foldText(text);
    for (final option in options) {
      if (foldText(option) == folded) return option;
    }
    return null;
  }

  List<String>? _optionList(Object value, String text) {
    final out = <String>{};
    if (value is List<Object?>) {
      for (final part in value.map(displayText)) {
        if (part.trim().isEmpty) continue;
        final option = _option(part);
        if (option == null) return null;
        out.add(option);
      }
      return out.toList();
    }
    final separator = RegExp('[,;]');
    // An option can hold a separator, so the longest option wins.
    final most = options.fold(
      0,
      (most, each) => math.max(most, separator.allMatches(each).length),
    );
    final ends = [
      for (final match in separator.allMatches(text)) match.start,
      text.length,
    ];
    var start = 0;
    for (var i = 0; i < ends.length; i++) {
      if (text.substring(start, ends[i]).trim().isNotEmpty) {
        String? option;
        var last = math.min(i + most, ends.length - 1);
        while ((option = _option(text.substring(start, ends[last]))) == null) {
          if (last-- == i) return null;
        }
        out.add(option!);
        i = last;
      }
      start = ends[i] + 1;
    }
    return out.toList();
  }

  /// Shows a stored value with its unit.
  String display(Object? value) {
    if (value == null) return '';
    final text = displayText(value);
    return unit == null || text.isEmpty ? text : '$text $unit';
  }
}
