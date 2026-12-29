import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../platform/files.dart';
import '../widgets/ask.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';

enum _Kind { page, pdf, wishlist, csv }

/// Lets the user share [ids], or the full collection as a CSV file.
Future<void> exportThings(
  BuildContext context, {
  required String title,
  required String collectionId,
  required List<String> ids,
}) async {
  final t = context.t;
  final kind = await choose(
    context,
    title: t.export,
    choices: [
      Choice(
        _Kind.page,
        t.exportPage,
        detail: t.exportPageHelp,
        icon: Icons.web,
      ),
      Choice(
        _Kind.pdf,
        t.exportPdf,
        detail: t.exportPdfHelp,
        icon: Icons.picture_as_pdf_outlined,
      ),
      Choice(
        _Kind.wishlist,
        t.exportWishlist,
        detail: t.exportWishlistHelp,
        icon: Icons.favorite_border,
      ),
      Choice(
        _Kind.csv,
        t.exportCsv,
        detail: t.exportCsvHelp,
        icon: Icons.table_chart_outlined,
      ),
    ],
  );
  if (kind == null || !context.mounted) return;
  final app = context.app;
  await tryTo(context, () async {
    switch (kind) {
      case _Kind.csv:
        await handOverText(
          await exportCsv(app.library, collectionId),
          name: '${fileName(title)}.csv',
          work: app.work,
        );
      case _Kind.wishlist:
        final items = await reportItems(
          app.library,
          ids,
          const PageOptions(photos: false),
        );
        final wanted = items.where((item) => item.wanted).toList();
        if (!context.mounted) return;
        if (wanted.isEmpty) return tell(context, t.wishlistEmpty);
        await shareText(wishlistText(t.wishlistOf(name: title), wanted));
      case _Kind.page || _Kind.pdf:
        await _exportReport(
          context,
          title: title,
          ids: ids,
          collectionId: collectionId,
          isPdf: kind == _Kind.pdf,
        );
    }
  });
}

Future<void> _exportReport(
  BuildContext context, {
  required String title,
  required List<String> ids,
  required String collectionId,
  required bool isPdf,
}) async {
  final t = context.t;
  final app = context.app;
  final options = await showDialog<PageOptions>(
    context: context,
    builder: (context) => _OptionsDialog(isPdf: isPdf, count: ids.length),
  );
  if (options == null || !context.mounted) return;
  final extension = isPdf ? 'pdf' : 'html';
  final file = File(p.join(app.work.path, '${newId()}.$extension'));
  try {
    final done = await withProgress(context, t.makingFile, (
      report,
      cancel,
    ) async {
      final items = await reportItems(app.library, ids, options);
      if (isPdf) {
        Future<Uint8List> font(String name) async => Uint8List.sublistView(
          await rootBundle.load('assets/fonts/$name.ttf'),
        );
        await writePdf(
          output: file,
          title: title,
          date: today(),
          items: items,
          photoRoot: app.photos.root.path,
          font: await font('NotoSans-Regular'),
          titleFont: await font('Newsreader'),
          fallback: [await font('DroidSansFallback')],
          onProgress: report,
          cancel: cancel,
        );
      } else {
        final type = await app.library.typeOfCollection(collectionId);
        await writeWebPage(
          output: file,
          title: title,
          subtitle: '${t.itemsCount(n: items.length)} · ${today()}',
          items: items,
          photoRoot: app.photos.root.path,
          photoRatio: type?.shape.ratio ?? 1,
          onProgress: report,
          cancel: cancel,
        );
      }
      return true;
    });
    if (done ?? false) {
      await handOver(file, name: '${fileName(title)}.$extension');
    }
  } finally {
    if (file.existsSync()) await file.delete();
  }
}

class _OptionsDialog extends StatefulWidget {
  const _OptionsDialog({required this.isPdf, required this.count});
  final bool isPdf;
  final int count;

  @override
  State<_OptionsDialog> createState() => _OptionsDialogState();
}

class _OptionsDialogState extends State<_OptionsDialog> {
  // An insurer needs the prices. A page for other people starts without them.
  late bool _prices = widget.isPdf;
  bool _locations = false;
  bool _loans = false;
  bool _notes = false;
  bool _photos = true;
  late bool _wishlist = !widget.isPdf;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget option(String label, bool now, ValueChanged<bool> onChanged) =>
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: now,
          onChanged: (on) => setState(() => onChanged(on)),
        );
    return AlertDialog(
      scrollable: true,
      title: Text(widget.isPdf ? t.exportPdf : t.exportPage),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${t.itemsCount(n: widget.count)}. ${t.exportPrivacy}'),
          const SizedBox(height: 8),
          option(t.photos, _photos, (on) => _photos = on),
          option(t.wishlist, _wishlist, (on) => _wishlist = on),
          option(t.pricesAndValues, _prices, (on) => _prices = on),
          option(t.locations, _locations, (on) => _locations = on),
          option(t.whoBorrowed, _loans, (on) => _loans = on),
          option(t.notes, _notes, (on) => _notes = on),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            PageOptions(
              prices: _prices,
              locations: _locations,
              loans: _loans,
              notes: _notes,
              photos: _photos,
              wishlist: _wishlist,
            ),
          ),
          child: Text(t.export),
        ),
      ],
    );
  }
}

/// Exports all data and all photos into one file.
class ExportAllScreen extends StatefulWidget {
  const ExportAllScreen({super.key});

  @override
  State<ExportAllScreen> createState() => _ExportAllScreenState();
}

class _ExportAllScreenState extends State<ExportAllScreen> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _locked = false;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  String? get _problem {
    if (!_locked) return null;
    final t = context.t;
    if (_password.text.length < 8) return t.passwordShort;
    if (_password.text != _again.text) return t.passwordDifferent;
    return null;
  }

  Future<void> _export() async {
    final t = context.t;
    final app = context.app;
    // Everyone can open the zip file. The other file needs the app.
    final extension = _locked ? 'kabinett' : 'zip';
    final file = File(p.join(app.work.path, '${newId()}.$extension'));
    try {
      final done = await withProgress(context, t.makingFile, (
        report,
        cancel,
      ) async {
        await exportBundle(
          app.store,
          app.photos,
          file,
          work: app.work,
          sodium: _locked ? app.sodium : null,
          password: _locked ? _password.text : null,
          onProgress: report,
          cancel: cancel,
        );
        return true;
      });
      if ((done ?? false) && mounted) {
        await tryTo(context, () async {
          final saved = await handOver(
            file,
            name: 'kabinett-${today()}.$extension',
          );
          if (saved && mounted) Navigator.pop(context);
        });
      }
    } finally {
      if (file.existsSync()) await file.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final problem = _problem;
    return Scaffold(
      appBar: AppBar(title: Text(t.exportAll)),
      body: PageBody(
        children: [
          Text(t.exportAllHelp),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.withPassword),
            subtitle: Text(t.withPasswordHelp),
            value: _locked,
            onChanged: (on) => setState(() => _locked = on),
          ),
          if (_locked) ...[
            const SizedBox(height: 8),
            for (final (text, label) in [
              (_password, t.password),
              (_again, t.passwordAgain),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: text,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(labelText: label),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            Text(problem ?? t.passwordLost),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: problem == null ? _export : null,
              child: Text(t.export),
            ),
          ),
        ],
      ),
    );
  }
}
