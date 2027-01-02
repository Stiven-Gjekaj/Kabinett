import 'dart:convert';

import 'expression.dart';
import 'field.dart';
import 'ids.dart';
import 'lookup_def.dart';
import 'reader.dart';
import 'text.dart';

const typeFormatVersion = 1;
const maxTypeBytes = 256 * 1024;
const maxFields = 60;

/// The form of the picture on an item card.
enum CardShape {
  card('card', 63 / 88),
  book('book', 2 / 3),
  square('square', 1),
  wide('wide', 4 / 3);

  const CardShape(this.id, this.ratio);

  final String id;

  /// The width divided by the height.
  final double ratio;
}

/// A kind of collectible. A built-in type has the same rules as each other
/// type.
class TypeDef {
  const TypeDef({
    required this.id,
    required this.version,
    required this.name,
    this.author = '',
    this.icon = 'shapes',
    this.about = '',
    this.notes = '',
    this.one = 'item',
    this.many = 'items',
    this.shape = CardShape.square,
    required this.thingFields,
    this.copyFields = const [],
    this.conditions = const [],
    required this.title,
    this.subtitle,
    this.badge,
    this.carryOver = const [],
    this.identity = const [],
    this.lookups = const [],
  });

  /// Reads a type file. Throws [InvalidFileException] with the first problem.
  factory TypeDef.parse(String text) =>
      TypeDef.fromJson(decodeUntrusted(text, maxBytes: maxTypeBytes));

  factory TypeDef.fromJson(Object? json) {
    final reader = ObjectReader(json, '');
    final format = reader.integer('formatVersion', min: 1);
    if (format > typeFormatVersion) {
      reader.fail(
        'formatVersion',
        'This type needs a newer version of the app',
      );
    }
    final id = reader.text('id');
    if (!isId(id)) reader.fail('id', 'This is not a correct id');

    final keys = <String>{};
    List<FieldDef> fields(String name) {
      final out = <FieldDef>[];
      for (final (i, raw) in reader.list(name, max: maxFields).indexed) {
        final field = FieldDef.fromJson(raw, '$name[$i]');
        if (!keys.add(field.key)) {
          throw InvalidFileException(
            'The key "${field.key}" is there two times',
            path: '$name[$i].key',
          );
        }
        out.add(field);
      }
      return out;
    }

    final thingFields = fields('thingFields');
    final thingKeys = {...keys};
    if (thingFields.isEmpty) {
      reader.fail('thingFields', 'A type needs one field or more');
    }
    final copyFields = fields('copyFields');
    _checkFormulas(thingFields, thingKeys, 'thingFields', thingFields);
    _checkFormulas(copyFields, keys, 'copyFields', [
      ...thingFields,
      ...copyFields,
    ]);

    final card = ObjectReader(reader.raw('card'), 'card');
    String? cardField(String key, {bool required = false}) {
      final value = required ? card.text(key) : card.optionalText(key);
      if (value != null && !thingKeys.contains(value)) {
        card.fail(key, 'There is no item field "$value"');
      }
      return value;
    }

    final shapeId = card.optionalText('shape') ?? 'square';
    final shape = CardShape.values.where((s) => s.id == shapeId).firstOrNull;
    if (shape == null) card.fail('shape', 'There is no shape "$shapeId"');
    final title = cardField('title', required: true)!;
    final subtitle = cardField('subtitle');
    final badge = cardField('badge');
    card.finish();

    List<String> references(String key, Set<String> known) {
      final values = reader.texts(key, max: maxFields * 2);
      for (final value in values) {
        if (!known.contains(value)) {
          reader.fail(key, 'There is no field "$value"');
        }
      }
      return values;
    }

    var one = 'item';
    var many = 'items';
    if (reader.has('noun')) {
      final noun = ObjectReader(reader.raw('noun'), 'noun');
      one = noun.text('one', max: 30);
      many = noun.text('many', max: 30);
      noun.finish();
    }
    final icon = reader.optionalText('icon', max: 30) ?? 'shapes';
    if (!RegExp(r'^[a-z0-9-]*$').hasMatch(icon)) {
      reader.fail('icon', 'This is not a correct icon name');
    }
    final storable = {
      for (final field in thingFields)
        if (!field.isCalculated) field.key,
    };
    final rawLookup = reader.raw('lookup');
    final type = TypeDef(
      id: id,
      version: reader.integer('version', min: 1, max: 1000000),
      name: reader.text('name', max: 60),
      author: reader.optionalText('author', max: 60) ?? '',
      icon: icon,
      about: reader.optionalText('about', max: 1000) ?? '',
      notes: reader.optionalText('notes', max: 2000) ?? '',
      one: one,
      many: many,
      shape: shape,
      thingFields: thingFields,
      copyFields: copyFields,
      conditions: reader.texts('conditions', max: 40, maxLength: 60),
      title: title,
      subtitle: subtitle,
      badge: badge,
      carryOver: references('carryOver', keys),
      identity: references('identity', thingKeys),
      lookups: LookupDef.readAll(rawLookup, storable),
    );
    reader.finish();
    return type;
  }

  /// Checks that each formula reads fields that exist, and has no circle.
  static void _checkFormulas(
    List<FieldDef> fields,
    Set<String> known,
    String path,
    List<FieldDef> all,
  ) {
    final reads = {
      for (final field in all)
        if (field.formula != null)
          field.key: Expression.parse(field.formula!).fields,
    };
    for (final (i, field) in fields.indexed) {
      if (field.formula == null) continue;
      Never fail(String message) =>
          throw InvalidFileException(message, path: '$path[$i].formula');
      for (final key in reads[field.key]!) {
        if (!known.contains(key)) fail('There is no field "$key"');
      }
      final seen = <String>{};
      final open = [...reads[field.key]!];
      while (open.isNotEmpty) {
        final key = open.removeLast();
        if (key == field.key) fail('The formula needs its own result');
        if (seen.add(key)) open.addAll(reads[key] ?? const {});
      }
    }
  }

  final String id;
  final int version;
  final String name;
  final String author;
  final String icon;

  /// What the type is for.
  final String about;

  /// What changed in this version.
  final String notes;
  final String one;
  final String many;
  final CardShape shape;
  final List<FieldDef> thingFields;
  final List<FieldDef> copyFields;
  final List<String> conditions;

  /// The keys of the fields on the item card.
  final String title;
  final String? subtitle;
  final String? badge;
  final List<String> carryOver;
  final List<String> identity;

  /// The online sources. The user selects one if there are more.
  final List<LookupDef> lookups;

  /// The source that gives full sets.
  LookupDef? get setSource =>
      lookups.where((lookup) => lookup.sets != null).firstOrNull;

  /// Each host that the type contacts.
  Set<String> get hosts => {for (final lookup in lookups) ...lookup.hosts};

  FieldDef? thingField(String? key) =>
      thingFields.where((f) => f.key == key).firstOrNull;

  FieldDef? copyField(String? key) =>
      copyFields.where((f) => f.key == key).firstOrNull;

  Iterable<FieldDef> get visibleThingFields =>
      thingFields.where((f) => !f.hidden);

  Iterable<FieldDef> get visibleCopyFields =>
      copyFields.where((f) => !f.hidden);

  TypeDef copyWith({
    String? id,
    int? version,
    String? name,
    String? author,
    String? icon,
    String? about,
    String? notes,
    String? one,
    String? many,
    CardShape? shape,
    List<FieldDef>? thingFields,
    List<FieldDef>? copyFields,
    List<String>? conditions,
    String? title,
    String? Function()? subtitle,
    String? Function()? badge,
    List<String>? carryOver,
    List<String>? identity,
    List<LookupDef>? lookups,
  }) => TypeDef(
    id: id ?? this.id,
    version: version ?? this.version,
    name: name ?? this.name,
    author: author ?? this.author,
    icon: icon ?? this.icon,
    about: about ?? this.about,
    notes: notes ?? this.notes,
    one: one ?? this.one,
    many: many ?? this.many,
    shape: shape ?? this.shape,
    thingFields: thingFields ?? this.thingFields,
    copyFields: copyFields ?? this.copyFields,
    conditions: conditions ?? this.conditions,
    title: title ?? this.title,
    subtitle: subtitle == null ? this.subtitle : subtitle(),
    badge: badge == null ? this.badge : badge(),
    carryOver: carryOver ?? this.carryOver,
    identity: identity ?? this.identity,
    lookups: lookups ?? this.lookups,
  );

  Map<String, Object?> toJson() => {
    'formatVersion': typeFormatVersion,
    'id': id,
    'version': version,
    'name': name,
    'author': author,
    'icon': icon,
    if (about.isNotEmpty) 'about': about,
    if (notes.isNotEmpty) 'notes': notes,
    'noun': {'one': one, 'many': many},
    'thingFields': [for (final field in thingFields) field.toJson()],
    'copyFields': [for (final field in copyFields) field.toJson()],
    'conditions': conditions,
    'card': {
      'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (badge != null) 'badge': badge,
      'shape': shape.id,
    },
    'carryOver': carryOver,
    'identity': identity,
    'lookup': LookupDef.writeAll(lookups),
  };

  /// The type as a file to share.
  String toFileText() =>
      '${const JsonEncoder.withIndent('  ').convert(forFile(toJson()))}\n';

  static final _words = RegExp('[a-z][a-z0-9_]*');

  /// Leaves out the hidden fields that nothing uses from the JSON of a type.
  ///
  /// A library keeps each field that the user removed, because its values stay.
  /// A file has no values, and it has a limit for the number of fields.
  static Map<String, Object?> forFile(Map<String, Object?> json) {
    const lists = ['thingFields', 'copyFields'];
    final hidden = <String, Map<String, Object?>>{};
    final open = <Object?>[
      for (final key in ['card', 'carryOver', 'identity', 'lookup']) json[key],
    ];
    for (final list in lists) {
      for (final field
          in (json[list]! as List<Object?>).cast<Map<String, Object?>>()) {
        field['hidden'] == true
            ? hidden[field['key']! as String] = field
            : open.add(field['formula']);
      }
    }
    // Each word can be the key of a field. A hidden field that is used can
    // have a formula with more fields.
    while (open.isNotEmpty) {
      for (final word in _words.allMatches(jsonEncode(open.removeLast()))) {
        final used = hidden.remove(word[0]);
        if (used != null) open.add(used['formula']);
      }
    }
    return {
      ...json,
      for (final list in lists)
        list: [
          for (final field in json[list]! as List<Object?>)
            if (!hidden.containsKey((field! as Map<String, Object?>)['key']))
              field,
        ],
    };
  }

  /// Calculates each formula field one time and adds the result to [values].
  ///
  /// A circle can exist after two devices change the type while they are
  /// apart. A field in a circle has no value.
  Map<String, Object?> calculate(
    Map<String, Object?> values, {
    Map<String, Object?> thingValues = const {},
    bool forCopy = false,
  }) {
    final results = <String, Object?>{};
    Object? read(String key) => results.containsKey(key)
        ? results[key]
        : values[key] ?? thingValues[key];
    for (final (key, formula) in _formulas(forCopy)) {
      results[key] = formula?.evaluate(read);
    }
    return {
      ...values,
      for (final field in forCopy ? copyFields : thingFields)
        if (field.isCalculated) field.key: read(field.key),
    };
  }

  static final _known = Expando<Map<bool, List<(String, Expression?)>>>();

  /// The formulas in an order in which each one comes after the formulas that
  /// it reads. A field in a circle comes first, and has no formula.
  List<(String, Expression?)> _formulas(bool forCopy) =>
      (_known[this] ??= {})[forCopy] ??= () {
        final formulas = <String, Expression?>{};
        for (final field in [...thingFields, if (forCopy) ...copyFields]) {
          if (field.formula == null) continue;
          try {
            formulas[field.key] = Expression.parse(field.formula!);
          } on ExpressionException {
            formulas[field.key] = null;
          }
        }
        bool isInCircle(String key) {
          final seen = <String>{};
          final open = [key];
          while (open.isNotEmpty) {
            for (final next
                in formulas[open.removeLast()]?.fields ?? const <String>{}) {
              if (next == key) return true;
              if (seen.add(next)) open.add(next);
            }
          }
          return false;
        }

        for (final key in formulas.keys.where(isInCircle).toList()) {
          formulas[key] = null;
        }
        final out = <(String, Expression?)>[];
        final done = <String>{};
        void add(String key) {
          if (!formulas.containsKey(key) || !done.add(key)) return;
          formulas[key]?.fields.forEach(add);
          out.add((key, formulas[key]));
        }

        formulas.keys.forEach(add);
        return out;
      }();

  /// The title of an item with these values.
  String titleOf(Map<String, Object?> values) {
    final direct = displayText(values[title]).trim();
    if (direct.isNotEmpty) return direct;
    for (final field in visibleThingFields) {
      final text = displayText(values[field.key]).trim();
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  /// The text that finds a duplicate. Null means that there is no warning.
  ///
  /// If an identity field is empty, the title is a part of the text. Without
  /// this, two items with only a set name look like the same item.
  String? identityOf(Map<String, Object?> values) {
    final parts = <String>[];
    var filled = 0;
    var empty = 0;
    for (final key in identity) {
      if (thingField(key)?.hidden ?? true) continue;
      final text = foldText(displayText(values[key]));
      text.isEmpty ? empty++ : filled++;
      parts.add(text);
    }
    if (filled == 0) return null;
    if (empty > 0) parts.add(foldText(titleOf(values)));
    return parts.join('\u001f');
  }
}
