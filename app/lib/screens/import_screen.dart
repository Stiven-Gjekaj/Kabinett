import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../data/queries.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'collection_screen.dart';
import 'new_collection_screen.dart';
import 'type_editor_screen.dart';

/// Reads a type or a checklist, but not a file that is too large.
Future<String> readSmallFile(File file) async {
  if (await file.length() > maxChecklistBytes) {
    throw const InvalidFileException('The file is too large');
  }
  try {
    return utf8.decode(await file.readAsBytes());
  } on FormatException {
    throw const InvalidFileException('This is not a text file');
  }
}

/// Asks for a file and finds out what it is.
Future<void> importAnything(BuildContext context) async {
  final file = await pickFile();
  if (file != null && context.mounted) await importFile(context, file);
}

/// The kinds of files that [importFile] knows.
bool canImport(String path) => const {
  '.json', '.csv', '.tsv', '.txt', '.zip', '.kabinett', //
}.contains(p.extension(path).toLowerCase());

/// Imports an export of the app, a type, a checklist, or a CSV file.
Future<void> importFile(BuildContext context, File file) =>
    tryTo(context, () async {
      final input = await file.open();
      final List<int> start;
      try {
        start = await input.read(512);
      } finally {
        await input.close();
      }
      if (!context.mounted) return;
      final isZip = start.length > 3 && start[0] == 0x50 && start[1] == 0x4b;
      if (isZip || await isSealedFile(file)) {
        if (context.mounted) await _importBundle(context, file);
        return;
      }
      final text = utf8.decode(start, allowMalformed: true).trimLeft();
      if (text.replaceFirst('\ufeff', '').startsWith('{')) {
        final shared = await readSmallFile(file);
        if (context.mounted) await openShared(context, shared);
        return;
      }
      if (!context.mounted) return;
      final id = await _askCollection(context, file);
      if (id != null && context.mounted) await _openCsv(context, id, file);
    });

// ---------------------------------------------------------------------------
// A type or a checklist
// ---------------------------------------------------------------------------

/// Shows a type or a checklist, and installs it after a yes.
Future<void> openShared(
  BuildContext context,
  String text, {
  String? collectionId,
}) async {
  final Object? json;
  try {
    json = jsonDecode(text.replaceFirst('\ufeff', ''));
  } on FormatException {
    throw const InvalidFileException('This is not a correct JSON file');
  }
  if (json is Map && json.containsKey('entries')) {
    await _openChecklist(context, Checklist.parse(text), collectionId);
  } else {
    await _openType(context, TypeDef.parse(text));
  }
}

Future<void> _openType(BuildContext context, TypeDef type) async {
  final t = context.t;
  final library = context.library;
  final now = await library.type(type.id);
  if (!context.mounted) return;
  if (now == null) {
    final yes = await goOver<bool>(context, _TypePreview(type));
    if (!(yes ?? false) || !context.mounted) return;
    await library.installType(type);
    if (!context.mounted) return;
    tell(
      context,
      t.typeInstalled(name: type.name),
      action: t.startCollection,
      onAction: () async {
        final id = await makeCollection(context, type);
        if (id != null && context.mounted) {
          await go<void>(context, CollectionScreen(id: id));
        }
      },
    );
    return;
  }
  if (type.version <= now.version) {
    final yes = await confirm(
      context,
      title: t.olderTitle(name: type.name),
      text: t.olderHelp(now: now.version, other: type.version),
      yes: t.next,
    );
    if (!yes || !context.mounted) return;
  }
  if (await applyTypeChange(context, type) && context.mounted) {
    tell(context, t.typeInstalled(name: type.name));
  }
}

/// All that a type from a stranger does, before the user installs it.
class _TypePreview extends StatelessWidget {
  const _TypePreview(this.type);
  final TypeDef type;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget field(FieldDef field) => ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(field.label),
      trailing: Text(kindText(t, field.kind), style: context.quiet),
    );
    return Scaffold(
      appBar: AppBar(title: Text(type.name)),
      body: PageBody(
        children: [
          Row(
            children: [
              Icon(typeIcon(type.icon), size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  [
                    if (type.author.isNotEmpty) t.byAuthor(name: type.author),
                    t.versionIs(n: type.version),
                  ].join(' · '),
                  style: context.quiet,
                ),
              ),
            ],
          ),
          if (type.about.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(type.about),
          ],
          Heading(t.contacts),
          Text(type.hosts.isEmpty ? t.contactsNothing : type.hosts.join('\n')),
          if (type.hosts.isNotEmpty) Text(t.contactsAsk, style: context.quiet),
          Heading(t.fieldsOfItem),
          ...type.visibleThingFields.map(field),
          if (type.visibleCopyFields.isNotEmpty) ...[
            Heading(t.fieldsOfCopy),
            ...type.visibleCopyFields.map(field),
          ],
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.install),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _openChecklist(
  BuildContext context,
  Checklist list,
  String? collectionId,
) async {
  final t = context.t;
  final app = context.app;
  final library = app.library;
  final type =
      await library.type(list.typeId) ??
      app.builtInTypes.where((each) => each.id == list.typeId).firstOrNull;
  if (type == null) {
    throw InvalidFileException(
      'This checklist needs a type that is not installed (${list.typeId})',
    );
  }
  if (!context.mounted) return;
  var id = collectionId;
  if (id != null && (await library.typeOfCollection(id))?.id != list.typeId) {
    id = null;
  }
  if (!context.mounted) return;
  id ??= await _collectionOf(context, type);
  if (id == null || !context.mounted) return;
  final before = await library.setOfChecklist(id, list.id);
  final lines = <String>[
    if (list.author.isNotEmpty) t.byAuthor(name: list.author),
    if ((list.source ?? '').isNotEmpty) t.dataFrom(source: list.source!),
    t.entriesCount(n: list.entries.length),
    if (list.notes.isNotEmpty) list.notes,
  ];
  if (before != null) {
    final change = await library.previewChecklist(before.id, list);
    lines.add(
      t.checklistChanges(
        added: change.added.length,
        changed: change.changed.length,
        removed: change.removed.length,
      ),
    );
  }
  if (!context.mounted) return;
  final yes = await confirm(
    context,
    title: list.name,
    text: lines.join('\n'),
    yes: before == null ? t.install : t.updateIt,
  );
  if (!yes || !context.mounted) return;
  final collection = id;
  final done = await withProgress(
    context,
    list.name,
    (_, _) => library.installChecklist(collection, list),
    canStop: false,
  );
  if (done != null && context.mounted) {
    tell(context, t.setAdded(name: list.name));
  }
}

/// Finds the collection for a type. It asks only if there is a choice.
Future<String?> _collectionOf(BuildContext context, TypeDef type) async {
  final all = await context.library.watchCollections().first;
  if (!context.mounted) return null;
  final fits = [
    for (final each in all)
      if (each.row.typeId == type.id) each.row,
  ];
  if (fits.length == 1) return fits.single.id;
  if (fits.isEmpty) return makeCollection(context, type);
  return choose(
    context,
    title: context.t.whichCollection,
    choices: [for (final each in fits) Choice(each.id, each.name)],
  );
}

// ---------------------------------------------------------------------------
// An export of the app
// ---------------------------------------------------------------------------

Future<void> _importBundle(BuildContext context, File file) async {
  final t = context.t;
  final app = context.app;
  final sealed = await isSealedFile(file);
  String? password;
  OpenedBundle? bundle;
  var wrong = false;
  while (bundle == null) {
    if (!context.mounted) return;
    if (sealed) {
      password = await askText(
        context,
        title: t.fileHasPassword,
        label: t.password,
        help: wrong ? t.wrongPassword : null,
        yes: t.open,
        secret: true,
      );
      if (password == null || !context.mounted) return;
    }
    final result = await withProgress<(OpenedBundle?,)>(
      context,
      t.examiningFile,
      (report, cancel) async {
        try {
          return (
            await OpenedBundle.open(
              file,
              work: app.work,
              sodium: app.sodium,
              password: password,
              onProgress: report,
              cancel: cancel,
            ),
          );
        } on WrongPasswordException {
          return (null,);
        }
      },
    );
    if (result == null) return;
    wrong = true;
    bundle = result.$1;
  }
  try {
    final change = await bundle.preview(app.store);
    if (!context.mounted) return;
    await goOver<void>(context, _BundleScreen(bundle, change));
  } finally {
    await bundle.close();
  }
}

/// What a merge does, in words. It is also for the sync and for tests.
List<(String, List<String>)> mergeLines(BuildContext context, MergeResult r) {
  final t = context.t;
  return [
    for (final (group, count, text) in [
      ('added', r.added, t.mergeAdded(n: r.added)),
      ('changed', r.changed, t.mergeChanged(n: r.changed)),
      ('restored', r.restored, t.mergeRestored(n: r.restored)),
      ('deleted', r.deleted, t.mergeDeleted(n: r.deleted)),
      ('erased', r.erased, t.mergeErased(n: r.erased)),
      ('conflicts', r.conflicts, t.mergeConflicts(n: r.conflicts)),
    ])
      if (count > 0) (text, r.examples[group] ?? const []),
  ];
}

class _BundleScreen extends StatelessWidget {
  const _BundleScreen(this.bundle, this.change);
  final OpenedBundle bundle;
  final MergeResult change;

  Future<void> _apply(BuildContext context, {required bool replace}) async {
    final t = context.t;
    final app = context.app;
    if (replace) {
      final yes = await confirm(
        context,
        title: t.replaceAllTitle,
        text: t.replaceAllHelp,
        yes: t.replace,
      );
      if (!yes || !context.mounted) return;
    }
    final done = await withProgress(context, t.importing, (
      report,
      cancel,
    ) async {
      if (!await isEmptyStore(app.store)) {
        await app.backUp(
          replace ? BackupReason.beforeRestore : BackupReason.beforeMerge,
          onProgress: report,
          cancel: cancel,
        );
      }
      cancel.check();
      replace
          ? await bundle.restore(
              app.store,
              app.photos,
              RestoreMode.match,
              onProgress: report,
              cancel: cancel,
            )
          : await bundle.apply(
              app.store,
              app.photos,
              onProgress: report,
              cancel: cancel,
            );
      return true;
    });
    if ((done ?? false) && context.mounted) {
      tell(context, t.importDone);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final counts = countsOf(bundle.data);
    final lines = mergeLines(context, change);
    return Scaffold(
      appBar: AppBar(title: Text(t.importFile)),
      body: PageBody(
        children: [
          Text(
            t.bundleHolds(
              things: counts['things']!,
              copies: counts['copies']!,
              photos: bundle.photos.length,
            ),
          ),
          Heading(t.whatHappens),
          if (lines.isEmpty) Text(t.mergeNothing),
          for (final (text, examples) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: context.letters.titleSmall),
                  if (examples.isNotEmpty)
                    Text(examples.take(6).join(', '), style: context.quiet),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: change.isEmpty
                    ? null
                    : () => _apply(context, replace: false),
                child: Text(t.joinIt),
              ),
              OutlinedButton(
                onPressed: () => _apply(context, replace: true),
                child: Text(t.replaceAll),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CSV
// ---------------------------------------------------------------------------

Future<void> importCsv(BuildContext context, String collectionId) async {
  final file = await pickFile(extensions: const ['csv', 'txt', 'tsv']);
  if (file == null || !context.mounted) return;
  await tryTo(context, () => _openCsv(context, collectionId, file));
}

Future<String?> _askCollection(BuildContext context, File file) async {
  final t = context.t;
  final app = context.app;
  final table = await _readTable(file);
  final known = {
    for (final map in app.csvMaps)
      if (map.fits(table.headers)) map.typeId,
  };
  final collections = await app.library.watchCollections().first;
  if (!context.mounted) return null;
  final picked = await choose<(String?,)>(
    context,
    title: t.whichCollection,
    choices: [
      // A collection with the type of the file comes first.
      for (final fits in const [true, false])
        for (final each in collections)
          if (known.contains(each.row.typeId) == fits)
            Choice((each.row.id,), each.row.name),
      Choice((null,), t.newCollection, icon: Icons.add),
    ],
  );
  if (picked == null || !context.mounted) return null;
  if (picked.$1 != null) return picked.$1;
  if (known.length == 1) {
    final type =
        await app.library.type(known.single) ??
        app.builtInTypes.firstWhere((each) => each.id == known.single);
    return context.mounted ? makeCollection(context, type) : null;
  }
  final made = Completer<String?>();
  await goOver<void>(
    context,
    NewCollectionScreen(
      onMade: (id) {
        if (!made.isCompleted) made.complete(id);
      },
    ),
  );
  if (!made.isCompleted) made.complete(null);
  return made.future;
}

Future<CsvTable> _readTable(File file) async {
  if (await file.length() > maxCsvBytes) {
    throw const InvalidFileException('The file is too large');
  }
  return CsvTable.read(await file.readAsBytes());
}

Future<void> _openCsv(BuildContext context, String id, File file) async {
  final table = await _readTable(file);
  if (!context.mounted) return;
  final type = await context.library.typeOfCollection(id);
  if (type == null || !context.mounted) return;
  await goOver<void>(
    context,
    CsvScreen(collectionId: id, type: type, table: table),
  );
}

/// Shows which column goes to which field, and what the import will do.
class CsvScreen extends StatefulWidget {
  const CsvScreen({
    super.key,
    required this.collectionId,
    required this.type,
    required this.table,
  });
  final String collectionId;
  final TypeDef type;
  final CsvTable table;

  @override
  State<CsvScreen> createState() => _CsvScreenState();
}

class _CsvScreenState extends State<CsvScreen> {
  CsvMap? _known;
  late CsvMap _map;
  String? _currency;
  CsvExisting _existing = CsvExisting.skip;
  bool _copyForEach = false;
  bool _leaveOut = false;
  CsvPlan? _plan;
  Object? _problem;
  int _turn = 0;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final app = context.app;
    _currency = app.settings.currency;
    _known = app.csvMaps
        .where(
          (map) =>
              map.typeId == widget.type.id && map.fits(widget.table.headers),
        )
        .firstOrNull;
    _map = _known ?? CsvMap.guess(widget.type, widget.table.headers);
    unawaited(_examine());
  }

  /// Makes a new plan. An older plan that still runs loses.
  Future<void> _examine() async {
    final turn = ++_turn;
    final library = context.library;
    setState(() {
      _plan = null;
      _problem = null;
    });
    try {
      final plan = await CsvPlan.make(
        library,
        widget.collectionId,
        widget.table,
        _map,
        CsvOptions(
          currency: _currency!,
          existing: _existing,
          copyForEach: _copyForEach,
          leaveOutBadValues: _leaveOut,
        ),
      );
      if (mounted && turn == _turn) setState(() => _plan = plan);
    } on Object catch (error) {
      if (mounted && turn == _turn) setState(() => _problem = error);
    }
  }

  void _setColumn(String header, String? target) {
    final old = _map.columns.where((each) => each.header == header).firstOrNull;
    _map = CsvMap(
      id: _map.id,
      name: _map.name,
      typeId: _map.typeId,
      needs: _map.needs,
      columns: [
        for (final each in _map.columns)
          if (each.header != header && each.target != target) each,
        if (target != null)
          old?.target == target ? old! : CsvColumn(header, target),
      ],
    );
    unawaited(_examine());
  }

  Future<void> _import(CsvPlan plan) async {
    final t = context.t;
    final app = context.app;
    final done = await withProgress(context, t.importing, (
      report,
      cancel,
    ) async {
      await app.backUp(
        BackupReason.beforeImport,
        onProgress: (part) => report(part * 0.3),
        cancel: cancel,
      );
      await plan.apply(
        onProgress: (part) => report(0.3 + part * 0.7),
        cancel: cancel,
      );
      return true;
    });
    if (!(done ?? false) || !mounted) return;
    tell(context, t.importDone);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final plan = _plan;
    final problem = _problem;
    final targets = csvTargets(widget.type);
    final sample = widget.table.rows.firstOrNull ?? const <String>[];
    return Scaffold(
      appBar: AppBar(title: Text(t.importCsv)),
      body: PageBody(
        children: [
          Text(
            [
              t.rowsCount(n: widget.table.rows.length),
              if (_known != null) t.fileFrom(name: _known!.name),
            ].join(' · '),
          ),
          Heading(t.whatHappens),
          if (problem != null)
            Text(problemText(t, problem))
          else if (plan == null)
            const LinearProgressIndicator()
          else ...[
            for (final (action, text) in [
              (CsvAction.add, t.csvAdd),
              (CsvAction.copyOfRow, t.csvCopyOfRow),
              (CsvAction.addToExisting, t.csvAddToExisting),
              (CsvAction.change, t.csvChange),
              (CsvAction.unchanged, t.csvUnchanged),
              (CsvAction.skip, t.csvSkip),
              (CsvAction.fail, t.csvFail),
            ])
              if (plan.count(action) > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('${plan.count(action)}  $text'),
                ),
            Text(t.csvNewCopies(n: plan.newCopies), style: context.quiet),
            if (plan.problems.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final each in plan.problems.take(5))
                Text(
                  t.csvProblem(
                    line: each.line,
                    column: each.column,
                    value: each.value,
                    reason: each.reason,
                  ),
                  style: context.quiet,
                ),
              if (plan.problems.length > 5)
                Text(t.andMore(n: plan.problems.length - 5)),
              TextButton(
                onPressed: () => tryTo(
                  context,
                  () => handOverText(
                    plan.problemFile(),
                    name: 'kabinett-problems.csv',
                    work: context.app.work,
                  ),
                ),
                child: Text(t.saveProblems),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: plan == null || plan.isEmpty
                  ? null
                  : () => _import(plan),
              child: Text(t.import),
            ),
          ),
          Heading(t.options),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.csvAddCopies),
            subtitle: Text(t.csvAddCopiesHelp),
            value: _existing == CsvExisting.addCopies,
            onChanged: (on) {
              _existing = on ? CsvExisting.addCopies : CsvExisting.skip;
              unawaited(_examine());
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.csvCopyForEach),
            subtitle: Text(t.csvCopyForEachHelp),
            value: _copyForEach,
            onChanged: (on) {
              _copyForEach = on;
              unawaited(_examine());
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.csvLeaveOut),
            subtitle: Text(t.csvLeaveOutHelp),
            value: _leaveOut,
            onChanged: (on) {
              _leaveOut = on;
              unawaited(_examine());
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.currencyIs(code: _currency!)),
            subtitle: Text(t.csvCurrencyHelp),
            trailing: const Icon(Icons.expand_more),
            onTap: () async {
              final code = await askCurrency(context, _currency!);
              if (code == null) return;
              _currency = code;
              unawaited(_examine());
            },
          ),
          Heading(t.columns),
          for (final (i, header) in widget.table.headers.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          header.isEmpty ? t.columnNumber(n: i + 1) : header,
                        ),
                        if (i < sample.length && sample[i].isNotEmpty)
                          Text(
                            sample[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.quiet,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButton<String?>(
                      isExpanded: true,
                      value: _map.columns
                          .where((each) => each.header == header)
                          .firstOrNull
                          ?.target,
                      hint: Text(t.leaveOut),
                      items: [
                        DropdownMenuItem(child: Text(t.leaveOut)),
                        for (final (label, target) in targets)
                          DropdownMenuItem(value: target, child: Text(label)),
                      ],
                      onChanged: (target) => _setColumn(header, target),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
