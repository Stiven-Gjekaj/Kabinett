import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';
import 'field.dart';
import 'text.dart';

enum QuickFilter { all, owned, wanted, duplicate, lent, missingPhoto }

enum FilterOp { equals, contains, atLeast, atMost, isEmpty, isNotEmpty }

/// One condition on a field of the thing or of its copies.
class FieldFilter {
  const FieldFilter(this.key, this.op, [this.value, this.onCopy = false]);

  factory FieldFilter.fromJson(Map<String, Object?> json) => FieldFilter(
    json['key'] as String,
    FilterOp.values.byName(json['op'] as String),
    json['value'],
    json['copy'] == true,
  );

  final String key;
  final FilterOp op;
  final Object? value;
  final bool onCopy;

  Map<String, Object?> toJson() => {
    'key': key,
    'op': op.name,
    if (value != null) 'value': value,
    if (onCopy) 'copy': true,
  };
}

/// The names of the sort orders that are not fields.
const sortByTitle = '_title';
const sortByAdded = '_added';
const sortByChanged = '_changed';

/// What a screen shows from a collection. A saved view holds the same data.
class ThingQuery {
  const ThingQuery({
    this.collectionId,
    this.text = '',
    this.quick = QuickFilter.all,
    this.filters = const [],
    this.tagId,
    this.locationId,
    this.sort = sortByTitle,
    this.descending = false,
    this.table = false,
    this.limit,
  });

  /// Reads a saved view. A part that this version does not know is left out.
  factory ThingQuery.fromJson(Object? json, {String? collectionId}) {
    final map = json is Map<String, Object?> ? json : const <String, Object?>{};
    final filters = <FieldFilter>[];
    if (map['filters'] case final List<Object?> list) {
      for (final each in list) {
        try {
          filters.add(FieldFilter.fromJson(each! as Map<String, Object?>));
        } catch (_) {
          continue;
        }
      }
    }
    final sort = map['sort'];
    return ThingQuery(
      collectionId: collectionId,
      text: map['text'] is String ? map['text']! as String : '',
      quick: QuickFilter.values.firstWhere(
        (each) => each.name == map['quick'],
        orElse: () => QuickFilter.all,
      ),
      filters: filters,
      tagId: map['tag'] is String ? map['tag']! as String : null,
      sort: sort is String && (sort.startsWith('_') || isFieldKey(sort))
          ? sort
          : sortByTitle,
      descending: map['descending'] == true,
      table: map['table'] == true,
    );
  }

  final String? collectionId;
  final String text;
  final QuickFilter quick;
  final List<FieldFilter> filters;
  final String? tagId;
  final String? locationId;
  final String sort;
  final bool descending;
  final bool table;
  final int? limit;

  bool get isPlain =>
      text.isEmpty &&
      quick == QuickFilter.all &&
      filters.isEmpty &&
      tagId == null &&
      locationId == null;

  ThingQuery copyWith({
    String? text,
    QuickFilter? quick,
    List<FieldFilter>? filters,
    String? Function()? tagId,
    String? Function()? locationId,
    String? sort,
    bool? descending,
    bool? table,
  }) => ThingQuery(
    collectionId: collectionId,
    text: text ?? this.text,
    quick: quick ?? this.quick,
    filters: filters ?? this.filters,
    tagId: tagId == null ? this.tagId : tagId(),
    locationId: locationId == null ? this.locationId : locationId(),
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
    table: table ?? this.table,
    limit: limit,
  );

  Map<String, Object?> toJson() => {
    if (text.isNotEmpty) 'text': text,
    if (quick != QuickFilter.all) 'quick': quick.name,
    if (filters.isNotEmpty) 'filters': [for (final f in filters) f.toJson()],
    if (tagId != null) 'tag': tagId,
    'sort': sort,
    if (descending) 'descending': true,
    if (table) 'table': true,
  };
}

/// One thing in a list, with the facts that a card shows.
class ThingSummary {
  ThingSummary({
    required this.id,
    required this.collectionId,
    required this.title,
    required this.values,
    required this.copies,
    required this.wanted,
    required this.lent,
    required this.cover,
  });

  final String id;
  final String collectionId;
  final String title;
  final Map<String, Object?> values;
  final int copies;
  final bool wanted;
  final bool lent;

  /// The hash of the first photo.
  final String? cover;
}

final _noWord = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Makes a search text for SQLite from what the user typed.
String? searchText(String typed) {
  final words = typed.split(_noWord).where(_letter.hasMatch);
  if (words.isEmpty) return null;
  // The signs of a Chinese word must be next to each other, as in the name.
  return words.map((word) => '"${indexText(word).trim()}"*').join(' ');
}

const _copyCount =
    '(SELECT count(*) FROM copies c WHERE c.thing_id = t.id AND c.alive)';
const _isLent =
    'EXISTS(SELECT 1 FROM copies c JOIN loans l ON l.copy_id = c.id '
    'WHERE c.thing_id = t.id AND c.alive AND l.alive '
    'AND l.date_returned IS NULL)';
const _cover =
    '(SELECT p.hash FROM photos p WHERE p.alive AND (p.owner_id = t.id OR '
    'p.owner_id IN (SELECT c.id FROM copies c '
    'WHERE c.thing_id = t.id AND c.alive)) '
    'ORDER BY p.owner_id != t.id, p.position, p.id LIMIT 1)';

extension ThingQueries on KabinettDatabase {
  Set<ResultSetImplementation<dynamic, dynamic>> get _sources => {
    things, collections, copies, loans, photos, thingTags, //
  };

  Selectable<ThingSummary> queryThings(ThingQuery query) {
    final where = <String>[
      't.alive',
      't.collection_id IN (SELECT id FROM collections WHERE alive)',
    ];
    final variables = <Variable>[];
    void add(String sql, [List<Object?> values = const []]) {
      where.add(sql);
      variables.addAll(values.map((value) => Variable(value)));
    }

    if (query.collectionId != null) {
      add('t.collection_id = ?', [query.collectionId]);
    }
    final text = searchText(query.text);
    if (text != null) {
      add('t.id IN (SELECT id FROM thing_search WHERE thing_search MATCH ?)', [
        text,
      ]);
    }
    switch (query.quick) {
      case QuickFilter.all:
        break;
      case QuickFilter.owned:
        add('$_copyCount > 0');
      case QuickFilter.wanted:
        add('t.wanted');
      case QuickFilter.duplicate:
        add('$_copyCount > 1');
      case QuickFilter.lent:
        add(_isLent);
      case QuickFilter.missingPhoto:
        add('$_cover IS NULL');
    }
    if (query.tagId != null) {
      add('t.id IN (SELECT thing_id FROM thing_tags WHERE tag_id = ?)', [
        query.tagId,
      ]);
    }
    if (query.locationId != null) {
      add(
        't.id IN (SELECT thing_id FROM copies WHERE alive AND location_id = ?)',
        [query.locationId],
      );
    }
    for (final filter in query.filters) {
      if (!isFieldKey(filter.key)) continue;
      final (sql, values) = _filterSql(filter);
      if (filter.onCopy) {
        add(
          'EXISTS(SELECT 1 FROM copies f WHERE f.thing_id = t.id '
          'AND f.alive AND $sql)',
          values,
        );
      } else {
        add(sql, values);
      }
    }
    final direction = query.descending ? 'DESC' : 'ASC';
    final sort = query.sort;
    final field = "json_extract(t.field_values, '\$.$sort')";
    final order = switch (sort) {
      sortByAdded => 't.created_at $direction, t.sort_title',
      sortByChanged => 't.updated_at $direction, t.sort_title',
      _ when isFieldKey(sort) =>
        // Empty values come last. Text that starts with a number sorts as a
        // number, so that 9 comes before 10.
        '$field IS NULL, '
            "CASE WHEN typeof($field) = 'text' AND $field NOT GLOB '[0-9]*' "
            'THEN 1 ELSE 0 END $direction, '
            "CASE WHEN typeof($field) = 'text' AND $field NOT GLOB '[0-9]*' "
            'THEN 0 ELSE CAST($field AS REAL) END $direction, '
            '$field COLLATE NOCASE $direction, t.sort_title',
      _ => 't.sort_title $direction',
    };
    return customSelect(
      'SELECT t.id, t.collection_id, t.title, t.field_values, t.wanted, '
      '$_copyCount AS copies, $_isLent AS lent, $_cover AS cover '
      'FROM things t WHERE ${where.join(' AND ')} '
      'ORDER BY $order, t.id'
      '${query.limit == null ? '' : ' LIMIT ${query.limit}'}',
      variables: variables,
      readsFrom: _sources,
    ).map(
      (row) => ThingSummary(
        id: row.read('id'),
        collectionId: row.read('collection_id'),
        title: row.read('title'),
        values: jsonDecode(
          row.read<String>('field_values'),
        ) as Map<String, Object?>,
        copies: row.read('copies'),
        wanted: row.read('wanted'),
        lent: row.read('lent'),
        cover: row.readNullable('cover'),
      ),
    );
  }

  static (String, List<Object?>) _filterSql(FieldFilter filter) {
    final table = filter.onCopy ? 'f' : 't';
    final field = "json_extract($table.field_values, '\$.${filter.key}')";
    final value = switch (filter.value) {
      true => 1,
      false => 0,
      final other => other,
    };
    return switch (filter.op) {
      FilterOp.equals => (
        // A multiple choice is a list. It matches if one entry is equal.
        "(CASE json_type($table.field_values, '\$.${filter.key}') "
            "WHEN 'array' THEN EXISTS(SELECT 1 FROM json_each("
            "$table.field_values, '\$.${filter.key}') WHERE value = ?) "
            'ELSE $field = ? COLLATE NOCASE END)',
        [value, value],
      ),
      FilterOp.contains => (
        "$field LIKE ? ESCAPE '\\'",
        ['%${'$value'.replaceAllMapped(RegExp(r'[%_\\]'), (m) => '\\${m[0]}')}%'],
      ),
      FilterOp.atLeast => ('$field >= ?', [value]),
      FilterOp.atMost => (
        // A date can be a year only, so 1999-05 is at most 1999.
        value is String
            ? 'substr($field, 1, ${value.length}) <= ?'
            : '$field <= ?',
        [value],
      ),
      FilterOp.isEmpty => ("coalesce($field, '') = ''", const []),
      FilterOp.isNotEmpty => ("coalesce($field, '') != ''", const []),
    };
  }
}
