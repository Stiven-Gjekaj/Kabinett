import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'gallery_screen.dart';

/// Reads a pasted list with one entry on each line.
///
/// A number at the start of a line becomes the number of the entry.
List<ChecklistEntry> entriesFromText(String text) {
  final out = <ChecklistEntry>[];
  final start = RegExp(
    r'^(#?(?:[A-Za-z]{0,6}[-/]?)?\d+[A-Za-z]?(?:/\d+)?)(?:[.):]|\s*[-\u2013\u2014]\s|\t|\s)\s*(.+)$',
  );
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || out.length >= maxChecklistEntries) continue;
    final match = start.firstMatch(line);
    final number = match?[1]!.replaceFirst('#', '');
    final fits = number != null && number.length <= 40;
    final label = fits ? match![2]!.trim() : line;
    out.add(
      ChecklistEntry(
        id: newId(),
        label: label.length > 300 ? label.substring(0, 300) : label,
        number: fits ? number : null,
      ),
    );
  }
  return out;
}

enum _Show { all, owned, missing }

/// One set: tap an entry to mark it as owned.
class SetScreen extends StatefulWidget {
  const SetScreen({super.key, required this.id, required this.type});
  final String id;
  final TypeDef type;

  @override
  State<SetScreen> createState() => _SetScreenState();
}

class _SetScreenState extends State<SetScreen> {
  _Show _show = _Show.all;
  String _search = '';
  final _busy = <String>{};

  Future<void> _tap(EntryState entry) async {
    final id = entry.row.id;
    if (!_busy.add(id)) return;
    final library = context.library;
    try {
      if (!entry.owned) {
        await library.markEntry(id);
      } else if (await library.unmarkEntry(id) == UnmarkResult.hasDetails) {
        if (!mounted) return;
        final t = context.t;
        final yes = await confirm(
          context,
          title: t.unmarkTitle(name: entry.row.label),
          text: t.unmarkHelp(n: entry.copies),
          yes: t.unmark,
        );
        if (yes) await library.unmarkEntry(id, force: true);
      }
    } on Object catch (error) {
      if (mounted) await showProblem(context, error);
    } finally {
      _busy.remove(id);
    }
  }

  Future<void> _entryMenu(EntryState entry) async {
    final t = context.t;
    final library = context.library;
    final thing = entry.row.thingId;
    final exists = thing != null && await library.thing(thing) != null;
    if (!mounted) return;
    final action = await choose<Future<void> Function()>(
      context,
      title: entry.row.label,
      choices: [
        if (exists)
          Choice(
            () async => openThing(context, thing),
            t.openItem,
            icon: Icons.open_in_full,
          ),
        if (!entry.owned && !exists)
          Choice(
            () async {
              final id = await library.addThing(
                (await library.watchSet(widget.id).first)!.collectionId,
                Library.entryValues(widget.type, entry.row),
                copies: 0,
                wanted: true,
              );
              await library.store.write([
                Edit(RecordKind.entry, entry.row.id, {'thing': id}),
              ]);
            },
            t.putOnWishlist,
            icon: Icons.favorite_border,
          ),
        Choice(
          () async {
            final label = await askText(
              context,
              title: t.rename,
              label: t.name,
              initial: entry.row.label,
            );
            if (label == null) return;
            await library.store.write([
              Edit(RecordKind.entry, entry.row.id, {'label': label}),
            ]);
          },
          t.rename,
          icon: Icons.edit_outlined,
        ),
        Choice(
          () => library.store.write([
            Edit.delete(RecordKind.entry, entry.row.id),
          ]),
          t.removeEntry,
          detail: t.removeEntryHelp,
          icon: Icons.delete_outline,
        ),
      ],
    );
    if (action != null && mounted) await tryTo(context, action);
  }

  Future<void> _menu(SetRow set) async {
    final t = context.t;
    final app = context.app;
    final library = app.library;
    final action = await choose<Future<void> Function()>(
      context,
      title: set.name,
      choices: [
        Choice(_addEntries, t.addEntries, icon: Icons.playlist_add),
        Choice(
          () async {
            final name = await askText(
              context,
              title: t.rename,
              label: t.name,
              initial: set.name,
            );
            if (name == null) return;
            await app.store.write([
              Edit(RecordKind.set, set.id, {'name': name}),
            ]);
          },
          t.rename,
          icon: Icons.edit_outlined,
        ),
        Choice(
          () async {
            final list = await library.checklistOf(
              set.id,
              author: app.settings.authorName ?? '',
            );
            await handOverText(
              list.toFileText(),
              name: '${fileName(set.name)}.json',
              work: app.work,
            );
          },
          t.shareChecklist,
          detail: t.shareChecklistHelp,
          icon: Icons.ios_share,
        ),
        Choice(
          () async {
            final list = await library.checklistOf(set.id);
            if (mounted) await publishChecklist(context, list);
          },
          t.publish,
          icon: Icons.storefront_outlined,
        ),
        Choice(
          () async {
            final yes = await confirm(
              context,
              title: t.deleteTitle(name: set.name),
              text: t.deleteSetHelp,
              yes: t.delete,
            );
            if (!yes || !mounted) return;
            await leaveAnd(
              context,
              (_) => app.store.write([Edit.delete(RecordKind.set, set.id)]),
            );
          },
          t.delete,
          icon: Icons.delete_outline,
        ),
      ],
    );
    if (action != null && mounted) await tryTo(context, action);
  }

  Future<void> _addEntries() async {
    final t = context.t;
    final library = context.library;
    final text = await askText(
      context,
      title: t.addEntries,
      label: t.entries,
      help: t.addEntriesHelp,
      yes: t.add,
      lines: 10,
    );
    if (text == null) return;
    final entries = entriesFromText(text);
    if (entries.isNotEmpty) await library.addEntries(widget.id, entries);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Live(
      stream: () => context.library.watchSet(widget.id),
      waiting: const Scaffold(),
      builder: (context, set) => set == null
          ? Scaffold(
              appBar: AppBar(),
              body: Empty(icon: Icons.checklist, title: t.setGone),
            )
          : ListWithDetails(
              list: Scaffold(
                appBar: AppBar(
                  title: BarTitle(set.name),
                  actions: [
                    IconButton(
                      tooltip: t.addEntries,
                      icon: const Icon(Icons.playlist_add),
                      onPressed: () => tryTo(context, _addEntries),
                    ),
                    IconButton(
                      tooltip: t.more,
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => _menu(set),
                    ),
                  ],
                ),
                body: Live(
                  stream: () => context.library.watchEntries(widget.id),
                  builder: (context, entries) => entries.isEmpty
                      ? Empty(
                          icon: Icons.playlist_add,
                          title: t.setEmpty,
                          text: t.addEntriesHelp,
                          actions: [
                            FilledButton(
                              onPressed: () => tryTo(context, _addEntries),
                              child: Text(t.addEntries),
                            ),
                          ],
                        )
                      : _list(set, entries),
                ),
              ),
            ),
    );
  }

  Widget _list(SetRow set, List<EntryState> entries) {
    final t = context.t;
    final owned = entries.where((entry) => entry.owned).length;
    final folded = foldText(_search);
    final shown = [
      for (final entry in entries)
        if ((_show == _Show.all || (_show == _Show.owned) == entry.owned) &&
            foldText(
              '${entry.row.number ?? ''} ${entry.row.label} '
              '${entry.row.variant ?? ''}',
            ).contains(folded))
          entry,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProgressLine(owned, entries.length),
              if (set.author.isNotEmpty || (set.source ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    [
                      if (set.author.isNotEmpty) t.byAuthor(name: set.author),
                      if ((set.source ?? '').isNotEmpty)
                        t.dataFrom(source: set.source!),
                    ].join(' · '),
                    style: context.quiet,
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  labelText: t.search,
                ),
                onChanged: (text) => setState(() => _search = text),
              ),
              const SizedBox(height: 8),
              Sideways(
                child: SegmentedButton<_Show>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: _Show.all, label: Text(t.all)),
                    ButtonSegment(value: _Show.owned, label: Text(t.owned)),
                    ButtonSegment(value: _Show.missing, label: Text(t.missing)),
                  ],
                  selected: {_show},
                  onSelectionChanged: (now) =>
                      setState(() => _show = now.single),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Empty(icon: Icons.checklist, title: t.nothingFound)
              : Live(
                  stream: () => context.library.watchSetCovers(widget.id),
                  waiting: _grid(shown, const {}),
                  builder: (context, covers) => _grid(shown, covers),
                ),
        ),
      ],
    );
  }

  Widget _grid(List<EntryState> shown, Map<String, String> covers) =>
      GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 116,
          mainAxisSpacing: 12,
          crossAxisSpacing: 10,
          mainAxisExtent:
              100 / widget.type.shape.ratio +
              MediaQuery.textScalerOf(context).scale(38),
        ),
        itemCount: shown.length,
        itemBuilder: (context, i) => _tile(shown[i], covers),
      );

  Widget _tile(EntryState entry, Map<String, String> covers) {
    final t = context.t;
    final row = entry.row;
    final number = row.number ?? '';
    return MergeSemantics(
      child: Semantics(
        button: true,
        checked: entry.owned,
        label: [
          number,
          row.label,
          ?row.variant,
          if (entry.copies > 1) t.copiesShort(n: entry.copies),
        ].join(' '),
        onLongPressHint: t.more,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => _tap(entry),
          onLongPress: () => _entryMenu(entry),
          onSecondaryTap: () => _entryMenu(entry),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Slot(
                      owned: entry.owned,
                      photo: covers[row.thingId],
                      text: number.isEmpty ? row.label : number,
                    ),
                    if (entry.owned)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.colors.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_circle,
                            size: 20,
                            color: context.colors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                row.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.letters.bodySmall,
              ),
              Text(
                row.variant ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.quiet.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
