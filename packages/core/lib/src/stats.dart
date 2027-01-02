import 'package:drift/drift.dart';

import 'database.dart';
import 'field.dart';
import 'money.dart';

/// The numbers at the top of the statistics.
class Totals {
  const Totals({
    required this.things,
    required this.copies,
    required this.wanted,
    required this.duplicates,
    required this.lent,
    required this.paid,
    required this.value,
    required this.valued,
  });

  /// The things with one copy or more.
  final int things;
  final int copies;
  final int wanted;
  final int duplicates;
  final int lent;

  /// One total for each currency, because the app does not convert money.
  final List<Money> paid;
  final List<Money> value;

  /// The number of copies that have a value.
  final int valued;
}

class ValuePoint {
  const ValuePoint(this.date, this.minor);
  final String date;
  final int minor;
}

/// The stamp of the amount of a value, for a query that names the table [v].
///
/// Two values can have the same date. The one with the newer stamp is newer.
String _stampOf(String v) =>
    '(SELECT r.stamp FROM registers r WHERE r.record_id = $v.id '
    "AND r.field = 'money')";

/// The order of the values of a copy, with the newest value at the end.
///
/// Each place that shows or adds values uses this order.
final List<OrderClauseGenerator<$CopyValuesTable>> newestValueLast = [
  (v) => OrderingTerm(expression: v.date),
  (_) => OrderingTerm(
    expression: CustomExpression<String>(_stampOf('copy_values')),
  ),
  (v) => OrderingTerm(expression: v.id),
];

const _alive =
    'FROM copies c JOIN things t ON t.id = c.thing_id AND t.alive '
    'JOIN collections k ON k.id = t.collection_id AND k.alive '
    'WHERE c.alive';

/// The numbers of one collection, or of all collections.
extension Statistics on KabinettDatabase {
  Set<ResultSetImplementation<dynamic, dynamic>> get _tables => {
    things, copies, collections, loans, copyValues, //
  };

  static String _in(String? collection) =>
      collection == null ? '' : ' AND t.collection_id = ?';

  static List<Variable> _variables(String? collection) => [
    if (collection != null) Variable(collection),
  ];

  Selectable<QueryRow> _rows(String sql, String? collection) =>
      customSelect(sql, variables: _variables(collection), readsFrom: _tables);

  /// The newest value of each copy.
  Future<Map<String, ValueRow>> newestValues() async => {
    for (final row
        in await (select(copyValues)
              ..where((v) => v.alive)
              ..orderBy(newestValueLast))
            .get())
      row.copyId: row,
  };

  Future<Totals> totals([String? collection]) async {
    final filter = _in(collection);
    final counts = await _rows(
      'SELECT coalesce(sum(n > 0), 0) AS things, coalesce(sum(n), 0) AS copies, '
      'coalesce(sum(wanted), 0) AS wanted, coalesce(sum(n > 1), 0) AS dupes '
      'FROM (SELECT t.wanted AS wanted, (SELECT count(*) FROM copies c '
      'WHERE c.thing_id = t.id AND c.alive) AS n FROM things t '
      'JOIN collections k ON k.id = t.collection_id AND k.alive '
      'WHERE t.alive$filter)',
      collection,
    ).getSingle();
    final lent = await _rows(
      'SELECT count(*) AS n $_alive$filter AND EXISTS(SELECT 1 FROM loans l '
      'WHERE l.copy_id = c.id AND l.alive AND l.date_returned IS NULL)',
      collection,
    ).getSingle();
    final paid = await _rows(
      'SELECT c.paid_currency AS currency, sum(c.paid_minor) AS minor '
      '$_alive$filter AND c.paid_minor IS NOT NULL GROUP BY 1 ORDER BY 2 DESC',
      collection,
    ).get();
    final value = await _rows(
      'SELECT currency, sum(minor) AS minor, count(*) AS n FROM ('
      'SELECT v.currency AS currency, v.minor AS minor, row_number() OVER ('
      'PARTITION BY v.copy_id ORDER BY v.date DESC, '
      '${_stampOf('v')} DESC, v.id DESC) AS place '
      '${_alive.replaceFirst('WHERE', 'JOIN copy_values v ON v.copy_id = c.id '
          'AND v.alive WHERE')}$filter) WHERE place = 1 '
      'GROUP BY 1 ORDER BY 2 DESC',
      collection,
    ).get();
    Money money(QueryRow row) => Money(row.read('minor'), row.read('currency'));
    return Totals(
      things: counts.read('things'),
      copies: counts.read('copies'),
      wanted: counts.read('wanted'),
      duplicates: counts.read('dupes'),
      lent: lent.read('n'),
      paid: paid.map(money).toList(),
      value: value.map(money).toList(),
      valued: value.fold(0, (sum, row) => sum + row.read<int>('n')),
    );
  }

  /// The total value on each date with a change, for each currency.
  ///
  /// A copy keeps its last value until the user adds a new one.
  Future<Map<String, List<ValuePoint>>> valueOverTime([
    String? collection,
  ]) async {
    final rows = await _rows(
      'SELECT v.copy_id AS copy, v.date AS date, v.minor AS minor, '
      'v.currency AS currency '
      '${_alive.replaceFirst('WHERE', 'JOIN copy_values v ON v.copy_id = c.id '
          'AND v.alive WHERE')}${_in(collection)} '
      'ORDER BY v.date, ${_stampOf('v')}, v.id',
      collection,
    ).get();
    final last = <String, Money>{};
    final sums = <String, int>{};
    final out = <String, List<ValuePoint>>{};
    for (final row in rows) {
      final copy = row.read<String>('copy');
      final date = row.read<String>('date');
      final next = Money(row.read('minor'), row.read('currency'));
      final before = last[copy];
      last[copy] = next;
      void put(String currency, int change) {
        final sum = sums[currency] = (sums[currency] ?? 0) + change;
        final points = out[currency] ??= [];
        if (points.isNotEmpty && points.last.date == date) points.removeLast();
        points.add(ValuePoint(date, sum));
      }

      if (before != null && before.currency != next.currency) {
        put(before.currency, -before.minor);
      }
      put(
        next.currency,
        next.minor - (before?.currency == next.currency ? before!.minor : 0),
      );
    }
    return out;
  }

  /// The number of owned things for each value of a field.
  ///
  /// An empty key holds the things without a value.
  Future<List<(String value, int count)>> breakdown(
    String collection,
    FieldDef field,
  ) async {
    final path = "'\$.${field.key}'";
    assert(isFieldKey(field.key));
    final isList = field.kind == FieldKind.multiChoice;
    final rows = await _rows(
      "SELECT coalesce(${isList ? 'e.value' : 'json_extract(t.field_values, $path)'}, '') "
      'AS value, count(*) AS n FROM things t '
      '${isList ? 'LEFT JOIN json_each(t.field_values, $path) e ' : ''}'
      'WHERE t.alive AND t.collection_id = ? AND EXISTS('
      'SELECT 1 FROM copies c WHERE c.thing_id = t.id AND c.alive) '
      'GROUP BY 1 ORDER BY 2 DESC, 1',
      collection,
    ).get();
    return [
      for (final row in rows)
        (
          switch (row.data['value']) {
            1 when field.kind == FieldKind.yesNo => 'Yes',
            0 when field.kind == FieldKind.yesNo => 'No',
            final other => '$other',
          },
          row.read('n'),
        ),
    ];
  }

  /// The number of copies in each condition.
  Future<List<(String value, int count)>> conditions(
    String? collection,
  ) async => [
    for (final row in await _rows(
      "SELECT coalesce(c.condition, '') AS value, count(*) AS n "
      '$_alive${_in(collection)} GROUP BY 1 ORDER BY 2 DESC, 1',
      collection,
    ).get())
      (row.read('value'), row.read('n')),
  ];
}
