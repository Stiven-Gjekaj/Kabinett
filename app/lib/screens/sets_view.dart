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
import 'import_screen.dart';
import 'lookup_screen.dart';
import 'set_screen.dart';

/// The sets of one collection with their progress.
class SetsView extends StatelessWidget {
  const SetsView({super.key, required this.collectionId, required this.type});
  final String collectionId;
  final TypeDef type;

  Future<void> _add(BuildContext context) async {
    final t = context.t;
    final library = context.library;
    void open(String id) => go<void>(context, SetScreen(id: id, type: type));
    final action = await choose<Future<void> Function()>(
      context,
      title: t.addSet,
      choices: [
        if (type.setSource != null)
          Choice(
            () async {
              final id = await goOver<String>(
                context,
                OnlineSetsScreen(collectionId: collectionId, type: type),
              );
              if (id != null && context.mounted) open(id);
            },
            t.setOnline(source: type.setSource!.source),
            icon: Icons.travel_explore,
          ),
        Choice(
          () => go<void>(
            context,
            GalleryScreen(kind: GalleryKind.checklist, typeId: type.id),
          ),
          t.setGallery,
          icon: Icons.storefront_outlined,
        ),
        Choice(
          () async {
            final file = await pickFile(extensions: const ['json']);
            if (file == null || !context.mounted) return;
            final text = await readSmallFile(file);
            if (!context.mounted) return;
            await openShared(context, text, collectionId: collectionId);
          },
          t.setFile,
          icon: Icons.file_open_outlined,
        ),
        Choice(
          () async {
            final name = await askText(
              context,
              title: t.setByHand,
              label: t.name,
              yes: t.make,
            );
            if (name != null) open(await library.addSet(collectionId, name));
          },
          t.setByHand,
          detail: t.setByHandHelp,
          icon: Icons.edit_outlined,
        ),
      ],
    );
    if (action != null && context.mounted) await tryTo(context, action);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Live(
      stream: () => context.library.watchSets(collectionId),
      builder: (context, sets) => sets.isEmpty
          ? Empty(
              icon: Icons.checklist,
              title: t.noSets,
              text: t.noSetsHelp,
              actions: [
                FilledButton(
                  onPressed: () => _add(context),
                  child: Text(t.addSet),
                ),
              ],
            )
          : Live(
              stream: context.library.watchProgress,
              builder: (context, progress) => PageBody(
                children: [
                  for (final set in sets)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () =>
                          go<void>(context, SetScreen(id: set.id, type: type)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(set.name, style: context.letters.titleMedium),
                            const SizedBox(height: 8),
                            ProgressLine(
                              progress[set.id]?.owned ?? 0,
                              progress[set.id]?.total ?? 0,
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _add(context),
                      icon: const Icon(Icons.add),
                      label: Text(t.addSet),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// The sets that an online source has.
class OnlineSetsScreen extends StatefulWidget {
  const OnlineSetsScreen({
    super.key,
    required this.collectionId,
    required this.type,
  });
  final String collectionId;
  final TypeDef type;

  @override
  State<OnlineSetsScreen> createState() => _OnlineSetsScreenState();
}

class _OnlineSetsScreenState extends State<OnlineSetsScreen> {
  List<LookupSet>? _sets;
  Object? _problem;
  String _search = '';

  LookupDef get _source => widget.type.setSource!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _problem = null);
    if (!await permitHosts(context, widget.type, _source.hosts)) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (!mounted) return;
    try {
      final sets = await context.app.lookup.sets(widget.type);
      if (mounted) setState(() => _sets = sets);
    } on Object catch (error) {
      if (mounted) setState(() => _problem = error);
    }
  }

  Future<void> _use(LookupSet set) async {
    final app = context.app;
    final id = await withProgress(context, set.name, (report, cancel) async {
      final list = await app.lookup.checklist(widget.type, set);
      return app.library.installChecklist(widget.collectionId, list);
    }, canStop: false);
    if (id != null && mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final sets = _sets;
    final problem = _problem;
    final folded = foldText(_search);
    final shown = [
      for (final set in sets ?? const <LookupSet>[])
        if (foldText(set.name).contains(folded)) set,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t.setOnline(source: _source.source))),
      body: problem != null
          ? Empty(
              icon: Icons.cloud_off_outlined,
              title: t.didNotWork,
              text: problemText(t, problem),
              actions: [
                FilledButton(onPressed: _load, child: Text(t.tryAgain)),
              ],
            )
          : sets == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      labelText: t.search,
                    ),
                    onChanged: (text) => setState(() => _search = text),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (context, i) => ListTile(
                      title: Text(shown[i].name),
                      subtitle: shown[i].count == null
                          ? null
                          : Text(t.entriesCount(n: shown[i].count!)),
                      onTap: () => _use(shown[i]),
                    ),
                  ),
                ),
                SourceCredit(_source),
              ],
            ),
    );
  }
}
