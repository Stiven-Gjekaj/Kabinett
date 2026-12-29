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
  List<(String, String)> facts(Iterable<FieldDef> fields, String json) {
    final all = jsonDecode(json) as Map<String, Object?>;
    return [
      for (final field in fields)
        if (field.display(all[field.key]) case final text when text.isNotEmpty)
          (field.label, text),
    ];
  }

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
              thing.fieldValues,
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
                  facts: facts(type.visibleCopyFields, copy.fieldValues),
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

  pw.Widget facts(List<(String, String)> rows) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final (label, value) in rows)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.RichText(
            text: pw.TextSpan(
              children: [
                pw.TextSpan(
                  text: '$label  ',
                  style: const pw.TextStyle(color: quiet),
                ),
                pw.TextSpan(text: _short(value)),
              ],
            ),
          ),
        ),
    ],
  );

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
    widgets.add(
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(
              color: PdfColor.fromInt(0xffd8d2c4),
              width: .5,
            ),
          ),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ...images,
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(_short(item.title), style: heading),
                  facts(item.facts),
                  for (final (n, copy) in item.copies.indexed)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 6),
                      child: facts([
                        if (item.copies.length > 1)
                          ('Copy', '${n + 1} of ${item.copies.length}'),
                        ..._copyFacts(copy),
                      ]),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    report(0.5 * i / items.length);
  }
  final copies = items.expand((item) => item.copies);
  document.addPage(
    pw.MultiPage(
      theme: theme,
      maxPages: 5000,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(48, 44, 48, 40),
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
        facts([
          ('Date', date),
          ('Items', '${items.length}'),
          ('Copies', '${copies.length}'),
          if (_sum(copies.map((c) => c.paid)) case final sum
              when sum.isNotEmpty)
            ('Total paid', sum),
          if (_sum(copies.map((c) => c.value)) case final sum
              when sum.isNotEmpty)
            ('Total value', sum),
        ]),
        pw.SizedBox(height: 10),
        ...widgets,
      ],
    ),
  );
  final part = File('$output.part');
  await part.writeAsBytes(await document.save());
  await part.rename(output);
  report(1);
};

/// One item must fit on one page.
String _short(String text) =>
    text.length > 1200 ? '${text.substring(0, 1200)}...' : text;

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
  final part = File('$output.part');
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
