import 'package:flutter/semantics.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/fields.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';

/// The numbers of one collection, or of all collections.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key, this.collectionId});
  final String? collectionId;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

typedef _Numbers = ({
  Totals totals,
  Map<String, List<ValuePoint>> values,
  List<(String, int)> parts,
});

/// The field of the breakdown that shows the condition of the copies.
const _condition = '_condition';

class _StatisticsScreenState extends State<StatisticsScreen> {
  late String? _collection = widget.collectionId;
  String? _field;

  static List<FieldDef> _fields(TypeDef type) => [
    for (final field in type.visibleThingFields)
      if (const {
        FieldKind.choice, FieldKind.multiChoice, FieldKind.yesNo, //
        FieldKind.rating, FieldKind.text, FieldKind.number,
      }.contains(field.kind))
        if (field.key != type.title) field,
  ];

  /// The first field with a list of options is the most useful start.
  static String _firstField(TypeDef type) =>
      _fields(type)
          .where((field) => field.kind == FieldKind.choice)
          .firstOrNull
          ?.key ??
      _condition;

  Stream<_Numbers> _numbers(TypeDef? type) async* {
    final db = context.app.db;
    final collection = _collection;
    final key = _field ?? (type == null ? _condition : _firstField(type));
    Future<_Numbers> read() async {
      final field = type?.thingField(key);
      return (
        totals: await db.totals(collection),
        values: await db.valueOverTime(collection),
        parts: field == null || collection == null
            ? await db.conditions(collection)
            : await db.breakdown(collection, field),
      );
    }

    yield await read();
    await for (final _ in db.tableUpdates()) {
      yield await read();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.statistics)),
      body: Live(
        stream: context.library.watchCollections,
        builder: (context, collections) {
          final card = collections
              .where((each) => each.row.id == _collection)
              .firstOrNull;
          final type = card?.type;
          return Live(
            keys: [_collection, _field],
            stream: () => _numbers(type),
            builder: (context, numbers) =>
                _page(collections, type, numbers, t.allCollections),
          );
        },
      ),
    );
  }

  Widget _page(
    List<CollectionCard> collections,
    TypeDef? type,
    _Numbers numbers,
    String all,
  ) {
    final t = context.t;
    final totals = numbers.totals;
    final fields = type == null ? const <FieldDef>[] : _fields(type);
    final key = _field ?? (type == null ? _condition : _firstField(type));
    Widget number(String label, int value) => ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 130),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: context.letters.headlineMedium),
            Text(label, style: context.quiet),
          ],
        ),
      ),
    );
    return PageBody(
      width: 860,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: DropdownMenu<String?>(
            initialSelection: _collection,
            requestFocusOnTap: false,
            label: Text(t.collection),
            dropdownMenuEntries: [
              DropdownMenuEntry(value: null, label: all),
              for (final each in collections)
                DropdownMenuEntry(value: each.row.id, label: each.row.name),
            ],
            onSelected: (id) => setState(() {
              _collection = id;
              _field = null;
            }),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 16,
          runSpacing: 20,
          children: [
            number(t.itemsOwned, totals.things),
            number(t.copies, totals.copies),
            number(t.duplicates, totals.duplicates),
            number(t.wanted, totals.wanted),
            number(t.lent, totals.lent),
          ],
        ),
        Heading(t.money),
        if (totals.paid.isEmpty && totals.value.isEmpty)
          Text(t.noMoney)
        else ...[
          // The value of a part must not look like a loss next to the price of
          // all copies. With more currencies, the count is not for one line.
          for (final each in totals.value)
            FactLine(
              totals.valued < totals.copies && totals.value.length == 1
                  ? t.valueNowOf(n: totals.valued, total: totals.copies)
                  : t.valueNow,
              money(each),
            ),
          for (final each in totals.paid) FactLine(t.paidTotal, money(each)),
          Text(
            t.valuedCount(n: totals.valued, total: totals.copies),
            style: context.quiet,
          ),
        ],
        for (final MapEntry(key: currency, value: points)
            in numbers.values.entries)
          if (points.length > 1) ...[
            Heading(t.valueOverTime(currency: currency)),
            ValueChart(points: points, currency: currency),
          ],
        Heading(t.breakdown),
        if (type != null)
          Align(
            alignment: Alignment.centerLeft,
            child: DropdownMenu<String>(
              key: ValueKey(type.id),
              initialSelection: key,
              requestFocusOnTap: false,
              label: Text(t.by),
              dropdownMenuEntries: [
                for (final field in fields)
                  DropdownMenuEntry(value: field.key, label: field.label),
                DropdownMenuEntry(value: _condition, label: t.condition),
              ],
              onSelected: (now) => setState(() => _field = now),
            ),
          )
        else
          Text(t.condition),
        const SizedBox(height: 12),
        if (numbers.parts.isEmpty) Text(t.nothing) else _Bars(numbers.parts),
        Heading(t.recentItems),
        Live(
          keys: [_collection],
          stream: () => context.library.watchRecent(collectionId: _collection),
          builder: (context, things) => Column(
            children: [
              if (things.isEmpty)
                Align(alignment: Alignment.centerLeft, child: Text(t.nothing)),
              for (final thing in things)
                ThingRowTile(
                  thing: thing,
                  type: collections
                      .where((each) => each.row.id == thing.collectionId)
                      .firstOrNull
                      ?.type,
                  onTap: () => openThing(context, thing.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class FactLine extends StatelessWidget {
  const FactLine(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Text(value, style: context.letters.titleMedium),
        ],
      ),
    ),
  );
}

/// The count of each value, as a bar with its number.
class _Bars extends StatefulWidget {
  const _Bars(this.parts);
  final List<(String, int)> parts;

  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> {
  static const _few = 12;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final parts = widget.parts;
    final most = parts.fold(1, (most, each) => each.$2 > most ? each.$2 : most);
    final shown = _all ? parts : parts.take(_few).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (value, count) in shown)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      value.isEmpty ? t.notSet : value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: value.isEmpty ? context.quiet : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: count / most,
                        child: Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: context.colors.primary,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text('$count', textAlign: TextAlign.end),
                  ),
                ],
              ),
            ),
          ),
        if (parts.length > shown.length)
          TextButton(
            onPressed: () => setState(() => _all = true),
            child: Text(t.showAll),
          ),
      ],
    );
  }
}

/// The value on each date. The line has steps, because a value stays the same
/// until the user records a new one.
class ValueChart extends StatefulWidget {
  const ValueChart({super.key, required this.points, required this.currency});
  final List<ValuePoint> points;
  final String currency;

  @override
  State<ValueChart> createState() => _ValueChartState();
}

class _ValueChartState extends State<ValueChart> {
  int? _at;
  bool _table = false;

  /// A date can be a year only, or a year and a month.
  static double _day(String date) {
    final parts = date.split('-').map(int.parse).toList();
    return DateTime.utc(
          parts[0],
          parts.length > 1 ? parts[1] : 1,
          parts.length > 2 ? parts[2] : 1,
        ).millisecondsSinceEpoch /
        Duration.millisecondsPerDay;
  }

  String _money(int minor) => money(Money(minor, widget.currency));

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final points = widget.points;
    final days = [for (final each in points) _day(each.date)];
    final first = days.first;
    final span = (days.last - first).clamp(1, double.infinity);
    final now = points[_at ?? points.length - 1];
    void find(double x, double width) {
      final day = first + x / width * span;
      var at = 0;
      for (final (i, each) in days.indexed) {
        if (each <= day) at = i;
      }
      if (at != _at) setState(() => _at = at);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_money(now.minor), style: context.letters.titleLarge),
        Text(now.date, style: context.quiet),
        const SizedBox(height: 8),
        if (_table)
          for (final each in points.reversed)
            FactLine(each.date, _money(each.minor))
        else
          Semantics(
            label: t.chartLabel(
              from: _money(points.first.minor),
              start: points.first.date,
              to: _money(points.last.minor),
              end: points.last.date,
            ),
            textDirection: Directionality.of(context),
            sortKey: const OrdinalSortKey(0),
            child: LayoutBuilder(
              builder: (context, box) => MouseRegion(
                onHover: (event) => find(event.localPosition.dx, box.maxWidth),
                onExit: (_) => setState(() => _at = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (tap) => find(tap.localPosition.dx, box.maxWidth),
                  onHorizontalDragUpdate: (drag) =>
                      find(drag.localPosition.dx, box.maxWidth),
                  child: CustomPaint(
                    size: Size(box.maxWidth, 180),
                    painter: _Steps(
                      points: [
                        for (final (i, each) in points.indexed)
                          ((days[i] - first) / span, each.minor.toDouble()),
                      ],
                      at: _at,
                      line: context.colors.primary,
                      grid: context.cabinet.line,
                      surface: context.colors.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Row(
          children: [
            if (!_table) Text(points.first.date, style: context.quiet),
            const Spacer(),
            if (!_table) Text(points.last.date, style: context.quiet),
          ],
        ),
        TextButton(
          onPressed: () => setState(() => _table = !_table),
          child: Text(_table ? t.showChart : t.showNumbers),
        ),
      ],
    );
  }
}

class _Steps extends CustomPainter {
  _Steps({
    required this.points,
    required this.at,
    required this.line,
    required this.grid,
    required this.surface,
  });
  final List<(double x, double value)> points;
  final int? at;
  final Color line;
  final Color grid;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 6.0;
    final most = points.fold<double>(
      1,
      (most, each) => each.$2 > most ? each.$2 : most,
    );
    Offset place((double, double) point) => Offset(
      edge + point.$1 * (size.width - 2 * edge),
      size.height - edge - point.$2 / most * (size.height - 2 * edge),
    );
    final thin = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final part in const [0.0, 0.5, 1.0]) {
      final y = edge + part * (size.height - 2 * edge);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
    final path = Path();
    for (final (i, each) in points.indexed) {
      final to = place(each);
      if (i == 0) {
        path.moveTo(to.dx, to.dy);
      } else {
        path
          ..lineTo(to.dx, place(points[i - 1]).dy)
          ..lineTo(to.dx, to.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2,
    );
    final mark = place(points[at ?? points.length - 1]);
    if (at != null) {
      canvas.drawLine(Offset(mark.dx, 0), Offset(mark.dx, size.height), thin);
    }
    canvas
      ..drawCircle(mark, 6, Paint()..color = surface)
      ..drawCircle(mark, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_Steps old) =>
      old.at != at || old.points != points || old.line != line;
}
