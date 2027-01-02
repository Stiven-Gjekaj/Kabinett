import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'database.dart';
import 'field.dart';
import 'job.dart';
import 'library.dart';
import 'money.dart';
import 'photos.dart';
import 'store.dart';
import 'type_def.dart';

/// One item in a report or on a web page. It holds plain text only.
class ReportItem {
  ReportItem({
    required this.id,
    required this.title,
    required this.facts,
    required this.copies,
    required this.wanted,
    required this.photos,
  });

  final String id;
  final String title;
  final List<(String label, String value)> facts;
  final List<ReportCopy> copies;
  final bool wanted;
  final List<String> photos;
}

class ReportCopy {
  ReportCopy({
    this.condition,
    this.paid,
    this.acquired,
    this.value,
    this.valueDate,
    this.location,
    this.borrower,
    this.notes = '',
    this.facts = const [],
  });

  final String? condition;
  final Money? paid;
  final String? acquired;
  final Money? value;
  final String? valueDate;
  final String? location;
  final String? borrower;
  final String notes;
  final List<(String label, String value)> facts;
}

/// The private facts that the user adds to a page. All of them start off.
class PageOptions {
  const PageOptions({
    this.prices = false,
    this.locations = false,
    this.loans = false,
    this.notes = false,
    this.photos = true,
    this.wishlist = true,
  });

  final bool prices;
  final bool locations;
  final bool loans;
  final bool notes;
  final bool photos;
  final bool wishlist;
}

String _money(Money money) => '${moneyText(money)} ${money.currency}';

/// Collects the facts of [things] in the order of the list.
///
/// A fact that [options] leaves out is not in the result at all.
Future<List<ReportItem>> reportItems(
  Library library,
  List<String> things,
  PageOptions options,
) async {
  final db = library.db;
  final wanted = things.toSet();
  final types = <String, TypeDef>{};
  for (final row in await db.select(db.collections).get()) {
    final type = await library.type(row.typeId);
    if (type != null) types[row.id] = type;
  }
  final rows = {
    for (final row in await (db.select(db.things)..where((t) => t.alive)).get())
      if (wanted.contains(row.id)) row.id: row,
  };
  final copies = <String, List<CopyRow>>{};
  for (final row
      in await (db.select(db.copies)
            ..where((c) => c.alive)
            ..orderBy([
              (c) => OrderingTerm(expression: c.createdAt),
              (c) => OrderingTerm(expression: c.id),
            ]))
          .get()) {
    if (rows.containsKey(row.thingId)) (copies[row.thingId] ??= []).add(row);
  }
  final values = <String, ValueRow>{};
  if (options.prices) {
    for (final row
        in await (db.select(db.copyValues)
              ..where((v) => v.alive)
              ..orderBy([
                (v) => OrderingTerm(expression: v.date),
                (v) => OrderingTerm(expression: v.id),
              ]))
            .get()) {
      values[row.copyId] = row;
    }
  }
  final locations = {
    if (options.locations)
      for (final row in await (db.select(
        db.locations,
      )..where((l) => l.alive)).get())
        row.id: row,
  };
  final loans = {
    if (options.loans)
      for (final row in await (db.select(
        db.loans,
      )..where((l) => l.alive & l.dateReturned.isNull())).get())
        row.copyId: row.borrower,
  };
  final photos = <String, List<String>>{};
  if (options.photos) {
    for (final row
        in await (db.select(db.photos)
              ..where((p) => p.alive)
              ..orderBy([
                (p) => OrderingTerm(expression: p.position),
                (p) => OrderingTerm(expression: p.id),
              ]))
            .get()) {
      (photos[row.ownerId] ??= []).add(row.hash);
    }
  }
  Map<String, Object?> read(String json) =>
      jsonDecode(json) as Map<String, Object?>;
  List<(String, String)> facts(
    Iterable<FieldDef> fields,
    Map<String, Object?> all,
  ) => [
    for (final field in fields)
      if (field.display(all[field.key]) case final text when text.isNotEmpty)
        (field.label, text),
  ];

  return [
    for (final id in things)
      if (rows[id] case final ThingRow thing)
        if (types[thing.collectionId] case final TypeDef type)
          ReportItem(
            id: id,
            title: thing.title,
            wanted: thing.wanted,
            facts: facts(
              type.visibleThingFields.where((f) => f.key != type.title),
              read(thing.fieldValues),
            ),
            copies: [
              for (final copy in copies[id] ?? const <CopyRow>[])
                ReportCopy(
                  condition: copy.condition,
                  acquired: options.prices ? copy.acquired : null,
                  paid: options.prices && copy.paidMinor != null
                      ? Money(copy.paidMinor!, copy.paidCurrency!)
                      : null,
                  value: values[copy.id] == null
                      ? null
                      : Money(
                          values[copy.id]!.minor,
                          values[copy.id]!.currency,
                        ),
                  valueDate: values[copy.id]?.date,
                  location: locations.isEmpty
                      ? null
                      : Library.pathOf(copy.locationId, locations).join(' / '),
                  borrower: loans[copy.id],
                  notes: options.notes ? copy.notes : '',
                  facts: facts(
                    type.visibleCopyFields,
                    type.calculate(
                      read(copy.fieldValues),
                      thingValues: read(thing.fieldValues),
                      forCopy: true,
                    ),
                  ),
                ),
            ],
            photos: {
              ...?photos[id],
              for (final copy in copies[id] ?? const <CopyRow>[])
                ...?photos[copy.id],
            }.toList(),
          ),
  ];
}

List<(String, String)> _copyFacts(ReportCopy copy) => [
  if (copy.condition != null) ('Condition', copy.condition!),
  if (copy.paid != null) ('Price paid', _money(copy.paid!)),
  if (copy.acquired != null) ('Date acquired', copy.acquired!),
  if (copy.value != null)
    ('Value', '${_money(copy.value!)} (${copy.valueDate})'),
  if (copy.location?.isNotEmpty ?? false) ('Location', copy.location!),
  if (copy.borrower != null) ('Lent to', copy.borrower!),
  ...copy.facts,
  if (copy.notes.isNotEmpty) ('Notes', copy.notes),
];

/// The totals of a list of items, one for each currency.
String _sum(Iterable<Money?> money) {
  final sums = <String, int>{};
  for (final each in money.nonNulls) {
    sums[each.currency] = (sums[each.currency] ?? 0) + each.minor;
  }
  return [
    for (final MapEntry(:key, :value) in sums.entries)
      _money(Money(value, key)),
  ].join(', ');
}

String _partOf(String output) => '$output.part';

/// Writes the insurance report as a PDF file.
///
/// [font] and [bold] are TrueType fonts. The fonts inside PDF know only the
/// letters of Western Europe.
Future<void> writePdf({
  required File output,
  required String title,
  required String date,
  required List<ReportItem> items,
  required String photoRoot,
  required Uint8List font,
  required Uint8List titleFont,
  List<Uint8List> fallback = const [],
  Report? onProgress,
  Cancel? cancel,
}) => runJob(
  _pdfJob(
    output.path,
    title,
    date,
    items,
    photoRoot,
    font,
    titleFont,
    fallback, //
  ),
  onProgress: onProgress,
  cancel: cancel,
  parts: [_partOf(output.path)],
);

Future<void> Function(Report) _pdfJob(
  String output,
  String title,
  String date,
  List<ReportItem> items,
  String photoRoot,
  Uint8List font,
  Uint8List titleFont,
  List<Uint8List> fallback,
) => (report) async {
  final photos = PhotoFolder(Directory(photoRoot));
  final serif = pw.Font.ttf(ByteData.sublistView(titleFont));
  final base = pw.Font.ttf(ByteData.sublistView(font));
  final others = [
    for (final each in fallback) pw.Font.ttf(ByteData.sublistView(each)),
  ];
  final theme = pw.ThemeData(
    defaultTextStyle: pw.TextStyle(
      font: base,
      fontBold: base,
      fontFallback: others,
      fontSize: 9,
      color: const PdfColor.fromInt(0xff1d1c1a),
    ),
  );
  const quiet = PdfColor.fromInt(0xff6a665e);
  final heading = pw.TextStyle(font: serif, fontFallback: others, fontSize: 13);
  final document = pw.Document(title: title, creator: 'Kabinett');
  const margin = pw.EdgeInsets.fromLTRB(48, 44, 48, 40);
  final pageWidth = PdfPageFormat.a4.width - margin.horizontal;

  /// One fact, in pieces of some lines. Each piece has its largest height.
  List<(pw.Widget, double)> fact(String label, String value, double width) => [
    for (final (i, (text, lines)) in _pieces(
      '$label  $value',
      width / 9,
      _maxLines,
    ).indexed)
      (
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.RichText(
            text: pw.TextSpan(
              children: [
                if (i == 0)
                  pw.TextSpan(
                    text: '$label  ',
                    style: const pw.TextStyle(color: quiet),
                  ),
                pw.TextSpan(
                  text: i == 0 ? text.substring(label.length + 2) : text,
                ),
              ],
            ),
          ),
        ),
        2 + 12.5 * lines,
      ),
  ];

  final widgets = <pw.Widget>[];
  for (final (i, item) in items.indexed) {
    final images = <pw.Widget>[];
    for (final hash in item.photos.take(3)) {
      final small = photos.thumbnail(hash);
      final file = small.existsSync() ? small : photos.file(hash);
      if (!file.existsSync()) continue;
      images.add(
        pw.Container(
          width: 76,
          height: 96,
          margin: const pw.EdgeInsets.only(right: 6),
          child: pw.Image(
            pw.MemoryImage(file.readAsBytesSync()),
            fit: pw.BoxFit.contain,
            alignment: pw.Alignment.topLeft,
          ),
        ),
      );
    }
    final left = 82.0 * images.length;
    final width = pageWidth - left;
    final parts = [
      [
        for (final (text, lines) in _pieces(item.title, width / 13, 20))
          (pw.Text(text, style: heading), 19.0 * lines),
        for (final (label, value) in item.facts) ...fact(label, value, width),
      ],
      for (final (n, copy) in item.copies.indexed)
        [
          (pw.SizedBox(height: 6), 6.0),
          for (final (label, value) in [
            if (item.copies.length > 1)
              ('Copy', '${n + 1} of ${item.copies.length}'),
            ..._copyFacts(copy),
          ])
            ...fact(label, value, width),
        ],
    ];
    // A page cannot split a block. The first block holds all that fits, so a
    // small item stays on one page. Then each copy is a block of its own, and
    // each fact of a copy that is higher than a block.
    final blocks = [<pw.Widget>[]];
    var room = _maxBlock;
    for (final part in parts) {
      final height = part.fold(0.0, (sum, line) => sum + line.$2);
      final isHigh = height > _maxBlock;
      if (blocks.last.isNotEmpty && (blocks.length > 1 || height > room)) {
        blocks.add([]);
        room = _maxBlock;
      }
      for (final (line, height) in part) {
        if (height > room || (isHigh && blocks.length > 1)) {
          blocks.add([]);
          room = _maxBlock;
        }
        blocks.last.add(line);
        room -= height;
      }
    }
    for (final (n, lines) in blocks.indexed) {
      final isLast = n == blocks.length - 1;
      widgets.add(
        pw.Container(
          padding: pw.EdgeInsets.only(
            top: n == 0 ? 10 : 0,
            bottom: isLast ? 10 : 0,
          ),
          decoration: isLast
              ? const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(
                      color: PdfColor.fromInt(0xffd8d2c4),
                      width: .5,
                    ),
                  ),
                )
              : null,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (n == 0) ...images else pw.SizedBox(width: left),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: lines,
                ),
              ),
            ],
          ),
        ),
      );
    }
    report(0.5 * i / items.length);
  }
  final copies = items.expand((item) => item.copies);
  document.addPage(
    pw.MultiPage(
      theme: theme,
      maxPages: 5000,
      pageFormat: PdfPageFormat.a4,
      margin: margin,
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(color: quiet),
        ),
      ),
      build: (context) => [
        pw.Text(title, style: heading.copyWith(fontSize: 22)),
        pw.SizedBox(height: 4),
        for (final (label, value) in [
          ('Date', date),
          ('Items', '${items.length}'),
          ('Copies', '${copies.length}'),
          if (_sum(copies.map((c) => c.paid)) case final sum
              when sum.isNotEmpty)
            ('Total paid', sum),
          if (_sum(copies.map((c) => c.value)) case final sum
              when sum.isNotEmpty)
            ('Total value', sum),
        ])
          for (final (line, _) in fact(label, value, pageWidth)) line,
        pw.SizedBox(height: 10),
        ...widgets,
      ],
    ),
  );
  final part = File(_partOf(output));
  await part.writeAsBytes(await document.save());
  await part.rename(output);
  report(1);
};

/// The largest height of a block. A page has room for 745 points.
const _maxBlock = 560.0;
const _maxLines = 30;

/// Splits a text at the ends of its lines, so that a piece has [maxLines] or
/// fewer. A line has the width of [ems] letters "M".
///
/// The number of lines is an estimate that is a little too high.
List<(String, int lines)> _pieces(String text, double ems, int maxLines) {
  final out = <(String, int)>[];
  var start = 0;
  var lines = 1;
  var used = 0.0;
  var word = 0.0;
  var wordAt = 0;
  void newLine(int at, int next) {
    if (lines == maxLines) {
      out.add((text.substring(start, at), lines));
      start = next;
      lines = 0;
    }
    lines++;
  }

  var at = 0;
  for (final rune in text.runes) {
    if (rune == 0x0a) {
      newLine(at, at + 1);
      used = word = 0;
    } else if (rune == 0x20 || rune == 0x09 || rune == 0x0d) {
      used += .3;
      word = 0;
    } else {
      final width = _narrow.contains(rune) ? .65 : 1.0;
      if (word == 0) wordAt = at;
      used += width;
      word += width;
      if (used > ems) {
        // The word goes to the next line, if it is not as long as a line.
        if (word > ems) {
          wordAt = at;
          word = width;
        }
        newLine(wordAt, wordAt);
        used = word;
      }
    }
    at += rune > 0xffff ? 2 : 1;
  }
  return out..add((text.substring(start), lines));
}

final _narrow = 'abcdefghijklnopqrstuvxyz0123456789.,:;-/()'.codeUnits.toSet();

/// Writes a web page that is one file. It has no script and loads nothing.
Future<void> writeWebPage({
  required File output,
  required String title,
  required String subtitle,
  required List<ReportItem> items,
  required String photoRoot,
  double photoRatio = 1,
  Report? onProgress,
  Cancel? cancel,
}) => runJob(
  _pageJob(output.path, title, subtitle, items, photoRoot, photoRatio),
  onProgress: onProgress,
  cancel: cancel,
  parts: [_partOf(output.path)],
);

Future<void> Function(Report) _pageJob(
  String output,
  String title,
  String subtitle,
  List<ReportItem> items,
  String photoRoot,
  double ratio,
) => (report) async {
  final photos = PhotoFolder(Directory(photoRoot));
  final part = File(_partOf(output));
  final out = part.openWrite();
  String safe(String text) => const HtmlEscape().convert(text);
  try {
    out.write(
      '<!doctype html><html lang="en"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1">'
      '<meta name="robots" content="noindex">'
      '<meta http-equiv="Content-Security-Policy" content="default-src '
      "'none'; img-src data:; style-src 'unsafe-inline'\">"
      '<title>${safe(title)}</title><style>${_pageStyle(ratio)}</style></head>'
      '<body><header><h1>${safe(title)}</h1><p>${safe(subtitle)}</p></header>'
      '<main>',
    );
    for (final (i, item) in items.indexed) {
      out.write('<article class="${item.copies.isEmpty ? 'missing' : ''}">');
      final hash = item.photos.firstOrNull;
      final small = hash == null ? null : photos.thumbnail(hash);
      if (small != null && small.existsSync()) {
        final data = base64Encode(await small.readAsBytes());
        out.write(
          '<img loading="lazy" alt="${safe(item.title)}" '
          'src="data:image/jpeg;base64,$data">',
        );
      } else {
        out.write('<div class="slot" aria-hidden="true"></div>');
      }
      out.write('<h2>${safe(item.title)}</h2>');
      if (item.wanted) out.write('<p class="badge">On the wishlist</p>');
      if (item.copies.length > 1) {
        out.write('<p class="badge">${item.copies.length} copies</p>');
      }
      void facts(List<(String, String)> rows) {
        if (rows.isEmpty) return;
        out.write('<dl>');
        for (final (label, value) in rows) {
          out.write('<dt>${safe(label)}</dt><dd>${safe(value)}</dd>');
        }
        out.write('</dl>');
      }

      facts(item.facts);
      for (final copy in item.copies) {
        facts(_copyFacts(copy));
      }
      out.write('</article>');
      if (i % 20 == 0) await out.flush();
      report(i / items.length);
    }
    out.write('</main><footer>Made with Kabinett</footer></body></html>');
    await out.close();
    await part.rename(output);
  } catch (_) {
    await out.close().catchError((_) {});
    if (part.existsSync()) part.deleteSync();
    rethrow;
  }
  report(1);
};

String _pageStyle(double ratio) =>
    ':root{color-scheme:light dark;--bg:#faf8f3;--slot:#ede9df;--ink:#1d1c1a;'
    '--quiet:#6a665e;--line:#8a8475}'
    '@media(prefers-color-scheme:dark){:root{--bg:#1f2a24;--slot:#2e3d34;'
    '--ink:#f1e9d8;--quiet:#b9b7a3;--line:#7f8f83}}'
    'body{margin:0 auto;padding:24px 16px;max-width:1200px;background:var(--bg);'
    'color:var(--ink);font:15px/1.45 system-ui,sans-serif}'
    'h1,h2{font-family:Newsreader,Georgia,serif;font-weight:500;margin:0}'
    'h1{font-size:32px}h2{font-size:18px;margin-top:8px;overflow-wrap:anywhere}'
    'header p,footer,dt,.badge{color:var(--quiet)}'
    'main{display:grid;gap:24px 16px;margin:24px 0;'
    'grid-template-columns:repeat(auto-fill,minmax(160px,1fr))}'
    'img,.slot{width:100%;aspect-ratio:$ratio;object-fit:contain;'
    'border-radius:4px;background:var(--slot);display:block}'
    '.missing .slot{background:none;outline:1px dashed var(--line);'
    'outline-offset:-1px}'
    'p{margin:2px 0}dl{display:grid;grid-template-columns:auto 1fr;gap:0 8px;'
    'margin:4px 0;font-size:13px}dd{margin:0;overflow-wrap:anywhere}';

/// The text list of a wishlist, to send to a friend.
String wishlistText(String title, List<ReportItem> items) => [
  title,
  for (final item in items)
    '- ${[item.title, ...item.facts.take(3).map((f) => f.$2)].join(', ')}',
].join('\n');
