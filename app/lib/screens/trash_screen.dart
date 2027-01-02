import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'backup_screen.dart' show timeText;

String kindName(Texts t, RecordKind kind) => switch (kind) {
  RecordKind.thing => t.oneItem,
  RecordKind.copy => t.oneCopy,
  RecordKind.collection => t.collection,
  RecordKind.set => t.oneSet,
  RecordKind.location => t.location,
  RecordKind.photo => t.onePhoto,
  RecordKind.loan => t.oneLoan,
  RecordKind.value => t.value,
  RecordKind.tag => t.tag,
  RecordKind.view => t.oneView,
  RecordKind.entry => t.oneEntry,
  RecordKind.type => t.oneType,
  _ => '',
};

/// The things that the user deleted.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  /// Erases records, and then the photos that nothing uses.
  Future<void> _erase(BuildContext context, List<String> ids) async {
    final t = context.t;
    final app = context.app;
    final yes = await confirm(
      context,
      title: t.eraseTitle(n: ids.length),
      text: t.eraseHelp,
      yes: t.erase,
    );
    if (!yes || !context.mounted) return;
    await tryTo(context, () async {
      final orphans = await app.store.purge(ids);
      await app.photos.remove(orphans);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final app = context.app;
    return Live(
      stream: () => app.library.trash().watch(),
      waiting: const Scaffold(),
      builder: (context, gone) => Scaffold(
        appBar: AppBar(
          title: Text(t.trash),
          actions: [
            if (gone.isNotEmpty)
              // A large text on the button hides the title of the page.
              if (context.hasLargeText)
                IconButton(
                  tooltip: t.emptyTrash,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () =>
                      _erase(context, [for (final each in gone) each.id]),
                )
              else
                TextButton(
                  onPressed: () =>
                      _erase(context, [for (final each in gone) each.id]),
                  child: Text(t.emptyTrash),
                ),
          ],
        ),
        body: gone.isEmpty
            ? Empty(
                icon: Icons.delete_outline,
                title: t.trashEmpty,
                text: t.trashHelp,
              )
            : ListView.builder(
                itemCount: gone.length,
                itemBuilder: (context, i) {
                  final each = gone[i];
                  return ListTile(
                    title: Text(
                      each.title.isEmpty ? kindName(t, each.kind) : each.title,
                    ),
                    subtitle: Text(
                      [
                        '${kindName(t, each.kind)} · ${timeText(each.at)}',
                        if (each.also.isNotEmpty)
                          t.restoresAlso(names: each.also.join(', ')),
                      ].join('\n'),
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: t.restore,
                          icon: const Icon(Icons.restore),
                          onPressed: () => tryTo(
                            context,
                            () => app.store.write([
                              Edit.restore(each.kind, each.id),
                            ]),
                          ),
                        ),
                        IconButton(
                          tooltip: t.erase,
                          icon: const Icon(Icons.delete_forever_outlined),
                          onPressed: () => _erase(context, [each.id]),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
