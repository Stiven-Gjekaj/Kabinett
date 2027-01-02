import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'field.dart';
import 'ids.dart';
import 'job.dart';
import 'library.dart';
import 'money.dart';
import 'reader.dart';
import 'stats.dart';
import 'store.dart';
import 'text.dart';
import 'type_def.dart';

const maxCsvBytes = 64 * 1024 * 1024;
const maxCsvRows = 100000;
const maxCopiesInRow = 999;

/// The parts of a copy or a thing that are not fields of the type.
enum CsvPart {
  condition('_condition', 'Condition'),
  paid('_paid', 'Price paid'),
  currency('_currency', 'Currency'),
  acquired('_acquired', 'Date acquired'),
  location('_location', 'Location'),
  notes('_notes', 'Notes'),
  tags('_tags', 'Tags'),
  wanted('_wanted', 'On the wishlist'),
  quantity('_quantity', 'Number of copies'),
  value('_value', 'Value'),
  valueCurrency('_value_currency', 'Currency of the value'),
  thing('_thing', 'Thing id'),
  copy('_copy', 'Copy id');

  const CsvPart(this.id, this.label);

  final String id;
  final String label;

  static CsvPart? of(String id) =>
      values.where((part) => part.id == id).firstOrNull;
}

/// The text of a file, as a head and rows.
class CsvTable {
  CsvTable(this.headers, this.rows);

  /// Reads a file of Excel or of a different app.
  factory CsvTable.read(Uint8List bytes) {
    if (bytes.length > maxCsvBytes) {
      throw const InvalidFileException('The file is too large');
    }
    if (bytes.length > 1 && bytes[0] == 0x50 && bytes[1] == 0x4b) {
      throw const InvalidFileException(
        'This is not a CSV file. Save the spreadsheet as CSV first.',
      );
    }
    final List<List<dynamic>> raw;
    try {
      final text = _text(bytes);
      final separator = _separator.firstMatch(text);
      raw = separator == null
          ? csv.decode(text)
          : Csv(
              fieldDelimiter: separator[1]!,
              autoDetect: false,
            ).decode(text.substring(separator.end));
    } on FormatException {
      throw const InvalidFileException('This is not a correct CSV file');
    }
    if (raw.length < 2) {
      throw const InvalidFileException('The file has no rows');
    }
    if (raw.length > maxCsvRows + 1) {
      throw const InvalidFileException('The file has more than 100000 rows');
    }
    final rows = [
      for (final row in raw) [for (final cell in row) _plain('${cell ?? ''}')],
    ];
    final head = rows.removeAt(0);
    if (head.length > 500 || head.every((cell) => cell.isEmpty)) {
      throw const InvalidFileException('The first row must hold the names');
    }
    rows.removeWhere((row) => row.every((cell) => cell.isEmpty));
    return CsvTable(head, rows);
  }

  final List<String> headers;
  final List<List<String>> rows;

  /// Some programs write their separator into the first line, for Excel.
  static final _separator = RegExp(
    r'^"?sep=([^"\r\n])"?[ \t]*(?:\r\n|\r|\n)',
    caseSensitive: false,
  );

  static String _text(Uint8List bytes) {
    if (bytes.length > 1 && bytes[0] == 0xff && bytes[1] == 0xfe) {
      return _utf16(bytes, Endian.little);
    }
    if (bytes.length > 1 && bytes[0] == 0xfe && bytes[1] == 0xff) {
      return _utf16(bytes, Endian.big);
    }
    try {
      final text = utf8.decode(bytes);
      return text.startsWith('\ufeff') ? text.substring(1) : text;
    } on FormatException {
      // An old version of Excel does not write UTF-8, but Windows-1252.
      return String.fromCharCodes([
        for (final byte in bytes)
          byte >= 0x80 && byte < 0xa0 ? _windows[byte - 0x80] : byte,
      ]);
    }
  }

  /// The signs 0x80 to 0x9F of Windows-1252. The rest is as in Unicode.
  static const _windows = [
    0x20ac, 0x81, 0x201a, 0x192, 0x201e, 0x2026, 0x2020, 0x2021, //
    0x2c6, 0x2030, 0x160, 0x2039, 0x152, 0x8d, 0x17d, 0x8f,
    0x90, 0x2018, 0x2019, 0x201c, 0x201d, 0x2022, 0x2013, 0x2014,
    0x2dc, 0x2122, 0x161, 0x203a, 0x153, 0x9d, 0x17e, 0x178,
  ];

  static String _utf16(Uint8List bytes, Endian endian) {
    final data = ByteData.sublistView(bytes);
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2) data.getUint16(i, endian),
    ]);
  }

  /// Removes the marks that keep a spreadsheet from a change of the text.
  static String _plain(String cell) {
    final text = cell.trim();
    if (text.length >= 3 && text.startsWith('="') && text.endsWith('"')) {
      return text.substring(2, text.length - 1);
    }
    if (text.length > 1 &&
        text.startsWith("'") &&
        _formulaStart.hasMatch(text.substring(1))) {
      return text.substring(1);
    }
    return text;
  }
}

/// A cell that starts like this can run as a formula in a spreadsheet.
///
/// A text can have the mark itself, such as '-5. It gets one more mark, so that
/// an import gives the same text back.
final _formulaStart = RegExp(r"^'*[=+\-@\t\r]");

/// Puts one column of a file into one place of the collection.
class CsvColumn {
  const CsvColumn(
    this.header,
    this.target, {
    this.replace = const {},
    this.scale = 1,
    this.year = false,
  });

  final String header;

  /// The key of a field, or the id of a [CsvPart].
  final String target;

  /// The new text for a text. A star is each other text, but not an empty
  /// cell. Empty text means that the cell has no value.
  final Map<String, String> replace;

  /// Each number is multiplied by this. An app with ratings from 1 to 10 has
  /// 0.5 here.
  final double scale;

  /// The column has a year as a number. A date has four digits for the year,
  /// and it has no year before 1.
  final bool year;

  String read(String cell) {
    final text = _replaced(cell);
    if (year) {
      final number = int.tryParse(text.trim());
      if (number == null) return text;
      return number < 1 ? '' : '$number'.padLeft(4, '0');
    }
    if (scale == 1) return text;
    final number = double.tryParse(text.trim());
    return number == null ? text : '${number * scale}';
  }

  String _replaced(String cell) {
    if (replace.isEmpty) return cell;
    final folded = foldText(cell);
    for (final MapEntry(:key, :value) in replace.entries) {
      if (key != '*' && foldText(key) == folded) return value;
    }
    return cell.isEmpty ? cell : replace['*'] ?? cell;
  }
}

/// Knows the columns of the file of one app.
class CsvMap {
  const CsvMap({
    required this.id,
    required this.name,
    required this.typeId,
    required this.needs,
    required this.columns,
  });

  factory CsvMap.fromJson(Object? json, [String path = '']) {
    final reader = ObjectReader(json, path);
    final columns = <CsvColumn>[];
    for (final (i, raw) in reader.list('columns', max: 200).indexed) {
      final inner = ObjectReader(raw, reader.at('columns[$i]'));
      final replace = <String, String>{};
      if (inner.has('replace')) {
        final pairs = ObjectReader(inner.raw('replace'), inner.at('replace'));
        for (final key in pairs.keys) {
          replace[key] = pairs.text(key, required: false);
        }
      }
      final target = inner.text('to');
      if (!isFieldKey(target) && CsvPart.of(target) == null) {
        inner.fail('to', 'There is no place "$target"');
      }
      final scale = inner.number('scale') ?? 1;
      if (scale <= 0) inner.fail('scale', 'This must be more than 0');
      columns.add(
        CsvColumn(
          inner.text('column'),
          target,
          replace: replace,
          scale: scale.toDouble(),
          year: inner.flag('year'),
        ),
      );
      inner.finish();
    }
    final map = CsvMap(
      id: reader.text('id'),
      name: reader.text('name'),
      typeId: reader.text('typeId'),
      needs: reader.texts('needs', max: 20),
      columns: columns,
    );
    reader.finish();
    return map;
  }

  /// Makes a map from names that agree with the names of the fields. It always
  /// understands a file that Kabinett wrote.
  factory CsvMap.guess(TypeDef type, List<String> headers) {
    final places = {
      for (final (label, target) in csvColumns(type)) foldText(label): target,
    };
    for (final field in [...type.thingFields, ...type.copyFields]) {
      if (!field.isCalculated) places.putIfAbsent(field.key, () => field.key);
    }
    final title = type.thingField(type.title);
    if (title != null && !title.isCalculated) {
      for (final name in const ['name', 'title', 'item']) {
        places.putIfAbsent(name, () => title.key);
      }
    }
    const others = {
      'quantity': CsvPart.quantity, 'qty': CsvPart.quantity, //
      'count': CsvPart.quantity, 'amount': CsvPart.quantity,
      'price': CsvPart.paid, 'purchase price': CsvPart.paid,
      'cost': CsvPart.paid, 'paid': CsvPart.paid,
      'purchase date': CsvPart.acquired, 'date bought': CsvPart.acquired,
      'folder': CsvPart.location, 'comment': CsvPart.notes,
      'comments': CsvPart.notes, 'grade': CsvPart.condition,
    };
    for (final MapEntry(:key, :value) in others.entries) {
      places.putIfAbsent(key, () => value.id);
    }
    final columns = <CsvColumn>[];
    final used = <String>{};
    for (final header in headers) {
      final target = places[foldText(header)];
      if (target != null && used.add(target)) {
        columns.add(CsvColumn(header, target));
      }
    }
    return CsvMap(
      id: 'guess',
      name: '',
      typeId: type.id,
      needs: const [],
      columns: columns,
    );
  }

  final String id;
  final String name;
  final String typeId;

  /// The columns that only a file of this app has together.
  final List<String> needs;

  /// If two columns go to one place, the first one with a value wins.
  final List<CsvColumn> columns;

  bool fits(List<String> headers) {
    final known = headers.map(foldText).toSet();
    return needs.isNotEmpty && needs.every((n) => known.contains(foldText(n)));
  }
}

/// The columns of an export of this type, with the place of each one.
List<(String label, String target)> csvColumns(TypeDef type) {
  final labels = <String>{};
  String free(String label, String other) {
    var name = label;
    if (!labels.add(foldText(name))) {
      name = '$label ($other)';
      if (!labels.add(foldText(name))) labels.add(foldText(name = other));
    }
    return name;
  }

  final parts = [
    for (final part in CsvPart.values)
      // An export writes the currency of a value next to its amount.
      if (part != CsvPart.quantity && part != CsvPart.valueCurrency)
        (free(part.label, part.id), part.id),
  ];
  return [
    parts.firstWhere((each) => each.$2 == CsvPart.thing.id),
    parts.firstWhere((each) => each.$2 == CsvPart.copy.id),
    for (final field in type.visibleThingFields)
      (free(field.label, field.key), field.key),
    ...parts.where(
      (each) => each.$2 != CsvPart.thing.id && each.$2 != CsvPart.copy.id,
    ),
    for (final field in type.visibleCopyFields)
      (free(field.label, field.key), field.key),
  ];
}

/// The places for a column of an import. A file of a different app can have
/// parts that an export does not write.
List<(String label, String target)> csvTargets(TypeDef type) {
  final columns = csvColumns(type);
  return [
    ...columns,
    for (final part in CsvPart.values)
      if (!columns.any((each) => each.$2 == part.id)) (part.label, part.id),
  ];
}

/// Puts quotation marks around the name of a tag that has a separator.
String _quotedTag(String name) =>
    name.contains(RegExp('[,;"]')) ? '"${name.replaceAll('"', '""')}"' : name;

/// Reads the tags of a cell, with or without quotation marks.
List<String> _splitTags(String cell) {
  final out = <String>[];
  final end = RegExp(r'\s*([,;]|$)');
  var at = 0;
  while (at < cell.length) {
    while (at < cell.length && cell[at].trim().isEmpty) {
      at++;
    }
    String? name;
    if (cell.startsWith('"', at)) {
      var close = cell.indexOf('"', at + 1);
      while (close >= 0 && cell.startsWith('"', close + 1)) {
        close = cell.indexOf('"', close + 2);
      }
      // A quotation mark inside a name, such as 12", starts nothing.
      final after = close < 0 ? null : end.matchAsPrefix(cell, close + 1);
      if (after != null) {
        name = cell.substring(at + 1, close).replaceAll('""', '"');
        at = after.end + (after[1]!.isEmpty ? 1 : 0);
      }
    }
    if (name == null) {
      final next = cell.indexOf(RegExp('[,;]'), at);
      name = cell.substring(at, next < 0 ? cell.length : next);
      at = next < 0 ? cell.length : next + 1;
    }
    if (name.trim().isNotEmpty) out.add(name.trim());
  }
  return out;
}

/// The newest value of each copy.
Future<Map<String, ValueRow>> _newestValues(KabinettDatabase db) async => {
  for (final row
      in await (db.select(db.copyValues)
            ..where((v) => v.alive)
            ..orderBy(newestValueLast))
          .get())
    row.copyId: row,
};

/// Writes a collection as CSV, with one row for each copy.
///
/// A thing without a copy has one row. A text that a spreadsheet can run as a
/// formula gets a mark in front of it.
Future<String> exportCsv(Library library, String collectionId) async {
  final db = library.db;
  final type = (await library.typeOfCollection(collectionId))!;
  final columns = csvColumns(type);
  final things =
      await (db.select(db.things)
            ..where((t) => t.collectionId.equals(collectionId) & t.alive)
            ..orderBy([
              (t) => OrderingTerm(expression: t.sortTitle),
              (t) => OrderingTerm(expression: t.id),
            ]))
          .get();
  final copies = <String, List<CopyRow>>{};
  final inCollection = db.selectOnly(db.things)
    ..addColumns([db.things.id])
    ..where(db.things.collectionId.equals(collectionId));
  for (final copy
      in await (db.select(db.copies)
            ..where((c) => c.alive & c.thingId.isInQuery(inCollection))
            ..orderBy([
              (c) => OrderingTerm(expression: c.createdAt),
              (c) => OrderingTerm(expression: c.id),
            ]))
          .get()) {
    (copies[copy.thingId] ??= []).add(copy);
  }
  final locations = {
    for (final row in await (db.select(
      db.locations,
    )..where((l) => l.alive)).get())
      row.id: row,
  };
  final tags = <String, List<String>>{};
  for (final row
      in await db
          .customSelect(
            'SELECT x.thing_id AS thing, g.name AS name FROM thing_tags x '
            'JOIN tags g ON g.id = x.tag_id WHERE g.alive ORDER BY g.name',
          )
          .get()) {
    (tags[row.read<String>('thing')] ??= []).add(row.read('name'));
  }
  final values = await _newestValues(db);

  String safe(String text) => _formulaStart.hasMatch(text) ? "'$text" : text;
  final rows = <List<Object?>>[
    [for (final (label, _) in columns) safe(label)],
  ];
  for (final thing in things) {
    final fields = jsonDecode(thing.fieldValues) as Map<String, Object?>;
    for (final copy in copies[thing.id] ?? const [null]) {
      final own = copy == null
          ? const <String, Object?>{}
          : type.calculate(
              jsonDecode(copy.fieldValues) as Map<String, Object?>,
              thingValues: fields,
              forCopy: true,
            );
      final paid = copy?.paidMinor == null
          ? null
          : Money(copy!.paidMinor!, copy.paidCurrency!);
      final newest = values[copy?.id];
      final value = newest == null
          ? null
          : Money(newest.minor, newest.currency);
      rows.add([
        for (final (_, target) in columns)
          switch (CsvPart.of(target)) {
            CsvPart.thing => thing.id,
            CsvPart.copy => copy?.id ?? '',
            CsvPart.condition => safe(copy?.condition ?? ''),
            CsvPart.paid => paid == null ? '' : moneyText(paid),
            CsvPart.currency => paid?.currency ?? '',
            CsvPart.acquired => copy?.acquired ?? '',
            CsvPart.location => safe(
              Library.pathOf(copy?.locationId, locations).join(' / '),
            ),
            CsvPart.notes => safe(copy?.notes ?? ''),
            CsvPart.tags => safe(
              (tags[thing.id] ?? const []).map(_quotedTag).join('; '),
            ),
            CsvPart.wanted => displayText(thing.wanted),
            CsvPart.value =>
              value == null ? '' : '${moneyText(value)} ${value.currency}',
            CsvPart.quantity || CsvPart.valueCurrency => '',
            null => switch (type.thingField(target) != null
                ? fields[target]
                : own[target]) {
              final num number => displayText(number),
              final List<Object?> list => safe(list.join('; ')),
              final other => safe(displayText(other)),
            },
          },
      ]);
    }
  }
  // Excel reads UTF-8 only with this mark.
  return '\ufeff${csv.encode(rows)}\r\n';
}

/// What to do with an item that the collection has already.
enum CsvExisting { skip, addCopies }

class CsvOptions {
  const CsvOptions({
    required this.currency,
    this.existing = CsvExisting.skip,
    this.copyForEach = false,
    this.leaveOutBadValues = false,
  });

  /// The currency of an amount that has no currency.
  final String currency;
  final CsvExisting existing;

  /// Gives one copy to an item that has none in the file. Many people never
  /// fill in the number of copies in their old app.
  final bool copyForEach;

  /// Imports a row without the values that do not fit. If this is off, the
  /// row fails.
  final bool leaveOutBadValues;
}

/// One value that did not fit.
class CsvProblem {
  const CsvProblem(this.line, this.column, this.value, this.reason);

  /// The number of the row in the file. The head is row 1.
  final int line;
  final String column;
  final String value;
  final String reason;
}

enum CsvAction { add, copyOfRow, addToExisting, skip, change, unchanged, fail }

/// What the import does with one row.
class CsvRow {
  CsvRow(this.line, this.title, this.action, {this.copies = 0});
  final int line;
  final String title;
  final CsvAction action;
  final int copies;
}

/// An import that changed nothing yet. The user sees this first.
class CsvPlan {
  CsvPlan._(this._library, this._collectionId, this._source);

  final Library _library;
  final String _collectionId;
  final String _source;
  final rows = <CsvRow>[];
  final problems = <CsvProblem>[];
  final _edits = <List<Edit>>[];
  final _newThings = <String>[];

  int count(CsvAction action) =>
      rows.where((row) => row.action == action).length;

  int get newCopies => rows.fold(0, (sum, row) => sum + row.copies);

  bool get isEmpty => _edits.isEmpty;

  /// Reads each row and compares it with the collection.
  static Future<CsvPlan> make(
    Library library,
    String collectionId,
    CsvTable table,
    CsvMap map,
    CsvOptions options, {
    Report? onProgress,
    Cancel? cancel,
  }) async {
    final type = (await library.typeOfCollection(collectionId))!;
    final plan = CsvPlan._(library, collectionId, map.name);
    final maker = await _PlanMaker.open(plan, type, map, options);
    for (final (i, row) in table.rows.indexed) {
      maker.add(table.headers, row, i + 2);
      if (i % 200 == 199) {
        onProgress?.call(i / table.rows.length);
        // Let the screen draw, and let the user stop this.
        await Future<void>.delayed(Duration.zero);
        cancel?.check();
      }
    }
    maker.finish();
    return plan;
  }

  /// Saves all rows, or no row.
  Future<void> apply({Report? onProgress, Cancel? cancel}) async {
    const step = 200;
    await _library.db.transaction(() async {
      for (var i = 0; i < _edits.length; i += step) {
        cancel?.check();
        final end = i + step > _edits.length ? _edits.length : i + step;
        await _library.store.write(
          _edits.sublist(i, end).expand((edits) => edits),
        );
        onProgress?.call(0.9 * end / _edits.length);
      }
      cancel?.check();
      await _library.linkThings(_collectionId, _newThings);
    });
    onProgress?.call(1);
  }

  /// The rows that failed as a CSV file, so that the user can correct them.
  String problemFile() =>
      '\ufeff${csv.encode([
        ['Row', 'Column', 'Value', 'Reason'],
        for (final each in problems) ['${each.line}', each.column, _formulaStart.hasMatch(each.value) ? "'${each.value}" : each.value, each.reason],
      ])}\r\n';
}

class _Known {
  _Known(
    this.id,
    this.title, {
    required this.fromFile,
    required this.copies,
    this.fileThing,
  });
  final String id;
  final String title;
  final bool fromFile;

  /// The id that the thing has in the file.
  final String? fileThing;
  int copies;
}

class _PlanMaker {
  _PlanMaker(
    this.plan,
    this.type,
    this.map,
    this.options,
    this.byIdentity,
    this.things,
    this.copiesOf,
    this.locations,
    this.tags,
    this.tagsOf,
    this.erased,
    this.newest,
  );

  static Future<_PlanMaker> open(
    CsvPlan plan,
    TypeDef type,
    CsvMap map,
    CsvOptions options,
  ) async {
    final db = plan._library.db;
    final things = <String, ThingRow>{};
    final copies = <String, List<CopyRow>>{};
    for (final row
        in await (db.select(db.things)..where(
              (t) => t.collectionId.equals(plan._collectionId) & t.alive,
            ))
            .get()) {
      things[row.id] = row;
    }
    for (final row in await (db.select(
      db.copies,
    )..where((c) => c.alive)).get()) {
      if (!things.containsKey(row.thingId)) continue;
      (copies[row.thingId] ??= []).add(row);
    }
    final rows = await (db.select(db.locations)..where((l) => l.alive)).get();
    final locations = {for (final row in rows) row.id: row};
    final paths = [
      for (final row in rows) (row.id, Library.pathOf(row.id, locations)),
    ]..sort((a, b) => b.$2.length.compareTo(a.$2.length));
    final places = <String, List<String>>{};
    for (final (id, path) in paths) {
      (places[foldText(path.join(' / '))] ??= []).add(id);
    }
    final tagsOf = <String, Set<String>>{};
    for (final row in await db.select(db.thingTags).get()) {
      (tagsOf[row.thingId] ??= {}).add(row.tagId);
    }
    return _PlanMaker(
      plan,
      type,
      map,
      options,
      {
        for (final thing in things.values)
          ?thing.identityKey: _Known(
            thing.id,
            thing.title,
            fromFile: false,
            copies: copies[thing.id]?.length ?? 0,
          ),
      },
      things,
      copies,
      places,
      {
        for (final row in await (db.select(
          db.tags,
        )..where((t) => t.alive)).get())
          foldText(row.name): row.id,
      },
      tagsOf,
      {for (final row in await db.select(db.purges).get()) row.id},
      await _newestValues(db),
    );
  }

  final CsvPlan plan;
  final TypeDef type;
  final CsvMap map;
  final CsvOptions options;
  final Map<String, _Known> byIdentity;
  final Map<String, ThingRow> things;
  final Map<String, List<CopyRow>> copiesOf;

  /// The places by the text of their path. The place with the most parts comes
  /// first.
  final Map<String, List<String>> locations;
  final Map<String, String> tags;
  final Map<String, Set<String>> tagsOf;
  final Set<String> erased;

  /// The newest value of each copy.
  final Map<String, ValueRow> newest;

  /// The things of the file by the id that they have in the file.
  final byFileId = <String, _Known>{};
  final setup = <Edit>[];
  final usedCopies = <String>{};

  static final _yes = {'yes', 'true', '1', 'y', 'x'};
  static final _no = {'no', 'false', '0', 'n'};

  void add(List<String> headers, List<String> row, int line) {
    final places = <String, int>{
      for (final (i, header) in headers.indexed.toList().reversed)
        foldText(header): i,
    };
    final cells = <String, (String value, CsvColumn column)>{};
    final mapped = <String>{};
    for (final column in map.columns) {
      final at = places[foldText(column.header)];
      if (at == null) continue;
      mapped.add(column.target);
      final value = column.read(at < row.length ? row[at] : '');
      if (value.isEmpty || cells.containsKey(column.target)) continue;
      cells[column.target] = (value, column);
    }
    final bad = <CsvProblem>[];
    CsvProblem problemOf(String target, String reason) => CsvProblem(
      line,
      cells[target]?.$2.header ?? CsvPart.of(target)?.label ?? '',
      cells[target]?.$1 ?? '',
      reason,
    );
    void problem(String target, String reason) {
      bad.add(problemOf(target, reason));
      // A value that does not fit is not an empty cell. It changes nothing.
      mapped.remove(target);
    }

    String? text(CsvPart part) => cells[part.id]?.$1;

    Map<String, Object?> fields(List<FieldDef> defs) {
      final out = <String, Object?>{};
      for (final field in defs) {
        final cell = cells[field.key]?.$1;
        if (cell == null || field.isCalculated) continue;
        final value = field.convert(cell);
        if (value == null) {
          problem(field.key, field.problemWith(cell) ?? 'This does not fit');
        } else if (value is! List || value.isNotEmpty) {
          out[field.key] = value;
        }
      }
      return out;
    }

    final values = fields(type.thingFields);
    final own = fields(type.copyFields);
    final currency = text(CsvPart.currency)?.toUpperCase() ?? options.currency;
    Money? money(CsvPart part, String currency) {
      final cell = text(part);
      if (cell == null) return null;
      final amount = parseMoney(cell, currency);
      if (amount == null) problem(part.id, 'This is not an amount');
      return amount;
    }

    final paid = money(CsvPart.paid, currency);
    final worth = money(
      CsvPart.value,
      text(CsvPart.valueCurrency)?.toUpperCase() ??
          newest[text(CsvPart.copy)]?.currency ??
          currency,
    );
    String? acquired;
    if (text(CsvPart.acquired) case final String cell) {
      const date = FieldDef(key: 'd', label: 'd', kind: FieldKind.date);
      acquired = date.convert(cell) as String?;
      if (acquired == null) {
        problem(CsvPart.acquired.id, date.problemWith(cell)!);
      }
    }
    var quantity = 1;
    if (text(CsvPart.quantity) case final String cell) {
      final number = num.tryParse(cell);
      if (number == null ||
          number != number.roundToDouble() ||
          number < 0 ||
          number > maxCopiesInRow) {
        problem(CsvPart.quantity.id, 'This is not a number of copies');
      } else {
        quantity = number.toInt();
      }
    }
    bool? wanted;
    if (text(CsvPart.wanted) case final String cell) {
      final folded = foldText(cell);
      wanted = _yes.contains(folded)
          ? true
          : _no.contains(folded)
          ? false
          : null;
      if (wanted == null) problem(CsvPart.wanted.id, 'This must be yes or no');
    }
    final tagNames = _tagNames(text(CsvPart.tags));
    if (tagNames.any((name) => name.length > maxValueText)) {
      problem(CsvPart.tags.id, 'The name of a tag is too long');
      tagNames.removeWhere((name) => name.length > maxValueText);
    }
    if ((text(CsvPart.location)?.length ?? 0) > maxLongText) {
      problem(CsvPart.location.id, 'This text is too long');
      cells.remove(CsvPart.location.id);
    }
    final fileThing = text(CsvPart.thing);
    final fileCopy = text(CsvPart.copy);
    if (cells.containsKey(CsvPart.quantity.id)) {
      if (quantity == 0 && options.copyForEach && wanted != true) quantity = 1;
    } else if (wanted == true && fileCopy == null) {
      quantity = 0;
    } else if (fileThing != null &&
        fileCopy == null &&
        mapped.contains(CsvPart.copy.id)) {
      // Kabinett wrote this row for a thing without a copy.
      quantity = options.copyForEach && wanted != true ? 1 : 0;
    }

    final title = type.titleOf(type.calculate(values));
    final missing = [
      for (final field in type.visibleThingFields)
        if (field.required && values[field.key] == null) field.label,
    ];
    if (title.isEmpty) missing.add(type.thingField(type.title)!.label);
    for (final label in missing.toSet()) {
      if (bad.any((each) => foldText(each.column) == foldText(label))) continue;
      bad.add(CsvProblem(line, label, '', 'This is missing'));
    }
    plan.problems.addAll(bad);
    if (missing.isNotEmpty || (bad.isNotEmpty && !options.leaveOutBadValues)) {
      plan.rows.add(CsvRow(line, title, CsvAction.fail));
      return;
    }

    Map<String, Object?> copyFields([String? place]) => {
      if (text(CsvPart.condition) case final String cell)
        'condition': _condition(cell),
      if (paid != null) 'paid': paid.toJson(),
      'acquired': ?acquired,
      if (text(CsvPart.location) case final String cell)
        'location': ?_location(cell, place),
      if (text(CsvPart.notes) case final String cell)
        'notes': cell.length > maxLongText
            ? cell.substring(0, maxLongText)
            : cell,
      for (final entry in own.entries) 'v:${entry.key}': entry.value,
    };

    // A row that names an item of this collection changes that item.
    final present = things[fileThing];
    if (present != null) {
      _change(
        present,
        line,
        mapped,
        values,
        wanted,
        _tags(tagNames).toSet(),
        fileCopy,
        copyFields(
          (copiesOf[present.id] ?? const [])
              .where((copy) => copy.id == fileCopy || !mapped.contains('_copy'))
              .firstOrNull
              ?.locationId,
        ),
        worth,
        cells.containsKey(CsvPart.quantity.id) &&
                mapped.contains(CsvPart.quantity.id)
            ? quantity
            : null,
        (target, reason) => plan.problems.add(problemOf(target, reason)),
      );
      return;
    }

    List<Edit> newCopies(String thingId, int count) => [
      for (var i = 0; i < count; i++) ..._copy(thingId, copyFields(), worth),
    ];
    final clock = plan._library.store.clock;
    final identity = type.identityOf(type.calculate(values));
    var known = byFileId[fileThing] ?? byIdentity[identity];
    if (fileThing != null &&
        known?.fileThing != null &&
        known?.fileThing != fileThing) {
      // The file says that these are two items.
      known = null;
    }
    if (known == null) {
      final id = newId();
      plan._edits.add([
        Edit(RecordKind.thing, id, {
          'owner': plan._collectionId,
          'created': clock.wallMillis,
          // Only a file of Kabinett says "wanted" about an item with a copy.
          'wanted': wanted == true && (quantity == 0 || fileThing != null),
          for (final entry in values.entries) 'v:${entry.key}': entry.value,
          for (final tag in _tags(tagNames)) 'tag:$tag': true,
        }),
        ...newCopies(id, quantity),
      ]);
      plan._newThings.add(id);
      final made = _Known(
        id,
        title,
        fromFile: true,
        copies: quantity,
        fileThing: fileThing,
      );
      if (identity != null) byIdentity.putIfAbsent(identity, () => made);
      if (fileThing != null) byFileId[fileThing] = made;
      plan.rows.add(CsvRow(line, title, CsvAction.add, copies: quantity));
      return;
    }
    final skip =
        !known.fromFile &&
        known.copies > 0 &&
        options.existing == CsvExisting.skip;
    if (skip || quantity == 0) {
      plan.rows.add(CsvRow(line, title, CsvAction.skip));
      return;
    }
    plan._edits.add([
      ...newCopies(known.id, quantity),
      Edit(RecordKind.thing, known.id, {
        'wanted': wanted == true && fileThing != null,
      }),
    ]);
    if (known.fromFile) known.copies += quantity;
    plan.rows.add(
      CsvRow(
        line,
        title,
        known.fromFile ? CsvAction.copyOfRow : CsvAction.addToExisting,
        copies: quantity,
      ),
    );
  }

  List<Edit> _copy(String thingId, Map<String, Object?> fields, Money? worth) {
    final id = newId();
    final clock = plan._library.store.clock;
    return [
      Edit(RecordKind.copy, id, {
        'owner': thingId,
        'created': clock.wallMillis,
        ...fields,
      }),
      if (worth != null) _value(id, worth),
    ];
  }

  /// Gives a copy its new value of today.
  Edit _value(String copyId, Money worth) {
    final today = DateTime.fromMillisecondsSinceEpoch(
      plan._library.store.clock.wallMillis,
    ).toIso8601String().substring(0, 10);
    final old = newest[copyId];
    // A value of today, or of a later day, gets the new amount. A second value
    // with the same date has no clear order.
    return old != null && old.date.compareTo(today) >= 0
        ? Edit(RecordKind.value, old.id, {
            'money': worth.toJson(),
            'source': plan._source,
          })
        : Edit(RecordKind.value, newId(), {
            'owner': copyId,
            'money': worth.toJson(),
            'date': today,
            'source': plan._source,
          });
  }

  /// Compares a row with its item. Only a real difference becomes an edit.
  void _change(
    ThingRow thing,
    int line,
    Set<String> mapped,
    Map<String, Object?> values,
    bool? wanted,
    Set<String> newTags,
    String? fileCopy,
    Map<String, Object?> copyFields,
    Money? worth,
    int? quantity,
    void Function(String target, String reason) problem,
  ) {
    final edits = <Edit>[];
    final old = jsonDecode(thing.fieldValues) as Map<String, Object?>;
    final fields = <String, Object?>{
      for (final field in type.thingFields)
        if (mapped.contains(field.key) &&
            !field.isCalculated &&
            !_same(old[field.key], values[field.key]))
          'v:${field.key}': values[field.key],
      if (wanted != null && wanted != thing.wanted) 'wanted': wanted,
    };
    if (mapped.contains(CsvPart.tags.id)) {
      final before = tagsOf[thing.id] ?? const <String>{};
      for (final tag in newTags.difference(before)) {
        fields['tag:$tag'] = true;
      }
      for (final tag in before.difference(newTags)) {
        fields['tag:$tag'] = false;
      }
    }
    if (fields.isNotEmpty) edits.add(Edit(RecordKind.thing, thing.id, fields));
    var added = 0;
    // With no column for the copy id, a row can only mean the one copy.
    final named = mapped.contains(CsvPart.copy.id);
    final all = copiesOf[thing.id] ?? const <CopyRow>[];
    final copy = named
        ? all.where((each) => each.id == fileCopy).firstOrNull
        : all.length == 1
        ? all.single
        : null;
    Map<String, Object?> differences(CopyRow copy) {
      final own = jsonDecode(copy.fieldValues) as Map<String, Object?>;
      final before = {
        'condition': copy.condition,
        'paid': copy.paidMinor == null
            ? null
            : Money(copy.paidMinor!, copy.paidCurrency!).toJson(),
        'acquired': copy.acquired,
        'location': copy.locationId,
        'notes': copy.notes.isEmpty ? null : copy.notes,
        for (final field in type.copyFields) 'v:${field.key}': own[field.key],
      };
      final change = <String, Object?>{};
      for (final MapEntry(:key, :value) in before.entries) {
        final target = key.startsWith('v:') ? key.substring(2) : '_$key';
        if (!mapped.contains(target)) continue;
        if (!_same(value, copyFields[key])) {
          change[key] = copyFields[key] ?? (key == 'notes' ? '' : null);
        }
      }
      return change;
    }

    bool isNewValue(CopyRow copy) {
      final old = newest[copy.id];
      return worth != null &&
          (old?.minor != worth.minor || old?.currency != worth.currency);
    }

    if (copy != null && usedCopies.add(copy.id)) {
      final change = differences(copy);
      if (change.isNotEmpty) edits.add(Edit(RecordKind.copy, copy.id, change));
      if (isNewValue(copy)) edits.add(_value(copy.id, worth!));
    } else if (named && fileCopy == null) {
      // The user added a row for one more copy.
      added = quantity ?? (copyFields.isNotEmpty || worth != null ? 1 : 0);
      for (var i = 0; i < added; i++) {
        edits.addAll(_copy(thing.id, copyFields, worth));
      }
    } else if (named) {
      problem(
        CsvPart.copy.id,
        copy == null
            ? 'This item has no such copy. The copy did not change'
            : 'Two rows have this copy. Only the first one changes it',
      );
    } else if ((copyFields.isNotEmpty || worth != null) &&
        all.every((copy) => differences(copy).isNotEmpty || isNewValue(copy))) {
      problem(
        CsvPart.copy.id,
        'The file does not say which copy this is. No copy changed',
      );
    }
    final here = named ? 1 : all.length;
    if (quantity != null && added == 0 && quantity != here) {
      problem(
        CsvPart.quantity.id,
        'The number of copies of an item that is here does not change',
      );
    }
    if (edits.isNotEmpty) plan._edits.add(edits);
    plan.rows.add(
      CsvRow(
        line,
        thing.title,
        edits.isEmpty ? CsvAction.unchanged : CsvAction.change,
        copies: added,
      ),
    );
  }

  static bool _same(Object? a, Object? b) =>
      a is num && b is num ? a == b : jsonEncode(a) == jsonEncode(b);

  String _condition(String cell) {
    final folded = foldText(cell);
    return type.conditions
            .where((each) => foldText(each) == folded)
            .firstOrNull ??
        (cell.length > 60 ? cell.substring(0, 60) : cell);
  }

  /// Finds a place by its path, or makes each part that is missing. If more
  /// places have this text, the copy stays at its [present] place.
  String? _location(String cell, String? present) {
    final names = cell
        .split(' / ')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .take(50)
        .toList();
    String textTo(int end) => foldText(names.sublist(0, end).join(' / '));
    final all = locations[textTo(names.length)] ?? const [];
    if (all.contains(present)) return present;
    // The name of a place can have a slash too, so the longest text that is
    // there wins.
    String? parent;
    var from = names.length;
    while (from > 0 && parent == null) {
      parent = locations[textTo(from)]?.first;
      if (parent == null) from--;
    }
    for (var i = from; i < names.length && i < 20; i++) {
      final id = newId();
      setup.add(
        Edit(RecordKind.location, id, {'name': names[i], 'parent': parent}),
      );
      locations[textTo(i + 1)] = [id];
      parent = id;
    }
    return parent;
  }

  /// Reads the names of the tags in a cell.
  List<String> _tagNames(String? cell) {
    if (cell == null) return const [];
    // An old export has no quotation marks around a name with a comma.
    if (tags.containsKey(foldText(cell))) return [cell];
    return _splitTags(cell);
  }

  /// Finds each tag by its name, or makes it.
  List<String> _tags(List<String> names) {
    final out = <String>[];
    for (final name in names) {
      final id = tags[foldText(name)] ??= () {
        // An erased id never comes back.
        var id = derivedId(['tag', foldText(name)]);
        for (var round = 1; erased.contains(id); round++) {
          id = derivedId(['tag', foldText(name), '$round']);
        }
        setup.add(
          Edit(RecordKind.tag, id, {'name': name, deletedField: false}),
        );
        return id;
      }();
      if (!out.contains(id)) out.add(id);
    }
    return out;
  }

  void finish() {
    if (setup.isNotEmpty) plan._edits.insert(0, setup);
  }
}
