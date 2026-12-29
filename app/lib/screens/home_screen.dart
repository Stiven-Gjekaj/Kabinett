import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../data/services.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'backup_screen.dart';
import 'collection_screen.dart';
import 'find_screen.dart';
import 'gallery_screen.dart';
import 'import_screen.dart';
import 'new_collection_screen.dart';
import 'type_editor_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Live(
    stream: context.library.watchCollections,
    waiting: const Scaffold(),
    builder: (context, cards) =>
        cards.isEmpty ? const _Welcome() : _Home(cards),
  );
}

void _open(BuildContext context, String id) =>
    go<void>(context, CollectionScreen(id: id));

class _Home extends StatelessWidget {
  const _Home(this.cards);
  final List<CollectionCard> cards;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.appName),
        actions: [
          IconButton(
            tooltip: t.newCollection,
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => goOver<void>(
              context,
              NewCollectionScreen(onMade: (id) => _open(context, id)),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverList.list(
              children: [
                Semantics(
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => go<void>(context, const FindScreen()),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          tooltip: t.scan,
                          icon: const Icon(Icons.qr_code_scanner),
                          onPressed: () => go<void>(
                            context,
                            const FindScreen(startWithScan: true),
                          ),
                        ),
                      ),
                      child: Text(t.doIHaveThis),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _Messages(),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisSpacing: 20,
                crossAxisSpacing: 16,
                mainAxisExtent:
                    170 + MediaQuery.textScalerOf(context).scale(76),
              ),
              itemCount: cards.length,
              itemBuilder: (context, i) => _Cover(cards[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover(this.card);
  final CollectionCard card;

  @override
  Widget build(BuildContext context) {
    final color = card.row.color;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => _open(context, card.row.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 160,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Column(
                  children: [
                    Expanded(
                      child: card.cover == null
                          ? ColoredBox(
                              color: context.cabinet.slot,
                              child: Center(
                                child: Icon(
                                  typeIcon(card.type.icon),
                                  size: 40,
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ),
                            )
                          : PhotoView(card.cover!),
                    ),
                    if (color != null)
                      ColoredBox(
                        color: Color(color),
                        child: const SizedBox(
                          height: 4,
                          width: double.infinity,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              card.row.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.letters.titleMedium,
            ),
            Text(
              '${card.things} ${card.things == 1 ? card.type.one : card.type.many}',
              maxLines: 1,
              style: context.quiet,
            ),
            if (card.total > 0) ...[
              const SizedBox(height: 6),
              ProgressLine(card.owned, card.total),
            ],
          ],
        ),
      ),
    );
  }
}

/// The messages that the user must see: backups and sync.
class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.backupState, app.settings]),
      builder: (context, _) {
        final state = app.backupState.value;
        final ask =
            state == BackupState.noFolder && !app.settings.askedForFolder;
        final broken =
            state == BackupState.folderGone || state == BackupState.failed;
        return Column(
          children: [
            if (ask || broken)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: NoteCard(
                  icon: broken
                      ? Icons.warning_amber_outlined
                      : Icons.shield_outlined,
                  isWarning: broken,
                  text: switch (state) {
                    BackupState.folderGone => t.backupFolderGone,
                    BackupState.failed => t.backupFailed,
                    _ => isPhone ? t.backupAskPhone : t.backupAsk,
                  },
                  action: broken ? t.openBackups : t.selectFolder,
                  onAction: broken
                      ? () => go<void>(context, const BackupScreen())
                      : () => selectBackupFolder(context),
                  onClose: broken
                      ? null
                      : () => app.settings.askedForFolder = true,
                ),
              ),
            Live(
              stream: context.library.watchNotices,
              builder: (context, notices) => notices.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: NoteCard(
                        icon: Icons.sync_problem_outlined,
                        text: [
                          for (final each in notices.take(3))
                            switch (each.kind) {
                              'keptEdited' => t.noticeKept(title: each.detail),
                              'erasedElsewhere' => t.noticeErased(
                                title: each.detail,
                              ),
                              _ => t.noticeLoop(title: each.detail),
                            },
                          if (notices.length > 3)
                            t.andMore(n: notices.length - 3),
                        ].join('\n'),
                        onClose: context.library.clearNotices,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// The first screen of a new user.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    void open(String id) => _open(context, id);
    Widget entry(
      IconData icon,
      String title,
      String text,
      VoidCallback onTap,
    ) => Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(text),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: PageBody(
          width: 560,
          children: [
            const SizedBox(height: 40),
            Text(t.appName, style: context.letters.displaySmall),
            const SizedBox(height: 8),
            Text(t.welcome, style: context.quiet),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () =>
                  goOver<void>(context, NewCollectionScreen(onMade: open)),
              child: Text(t.startCollection),
            ),
            const SizedBox(height: 24),
            entry(
              Icons.storefront_outlined,
              t.gallery,
              t.welcomeGallery,
              () => go<void>(context, const GalleryScreen()),
            ),
            const SizedBox(height: 8),
            entry(
              Icons.edit_outlined,
              t.makeOwnType,
              t.welcomeOwn,
              () => makeOwnType(context, onMade: open),
            ),
            const SizedBox(height: 8),
            entry(
              Icons.file_open_outlined,
              t.importFile,
              t.welcomeImport,
              () => importAnything(context),
            ),
            const SizedBox(height: 8),
            entry(
              Icons.settings_backup_restore,
              t.restoreBackup,
              t.welcomeRestore,
              () => go<void>(context, const BackupScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Makes a type and then a collection of it.
Future<void> makeOwnType(
  BuildContext context, {
  required ValueChanged<String> onMade,
}) async {
  final type = await goOver<TypeDef>(context, const TypeEditorScreen());
  if (type == null || !context.mounted) return;
  final id = await makeCollection(context, type);
  if (id != null) onMade(id);
}

/// Asks for a folder outside the app, and makes the first backup in it.
Future<void> selectBackupFolder(BuildContext context) async {
  final app = context.app;
  await tryTo(context, () async {
    if (!await app.selectBackupFolder()) return;
    if (!context.mounted) return;
    await withProgress(
      context,
      context.t.makingBackup,
      (report, cancel) =>
          app.backUp(BackupReason.manual, onProgress: report, cancel: cancel),
    );
    if (context.mounted) tell(context, context.t.backupMade);
  });
}
