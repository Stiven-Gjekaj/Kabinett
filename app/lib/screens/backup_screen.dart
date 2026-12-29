import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/services.dart';
import '../l10n/texts.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'export_screen.dart';
import 'home_screen.dart' show selectBackupFolder;

String reasonText(Texts t, BackupReason reason) => switch (reason) {
  BackupReason.daily => t.reasonDaily,
  BackupReason.manual => t.reasonManual,
  BackupReason.beforeImport => t.reasonImport,
  BackupReason.beforeMerge => t.reasonMerge,
  BackupReason.beforeTypeChange => t.reasonType,
  BackupReason.beforeRestore => t.reasonRestore,
  BackupReason.beforeSync => t.reasonSync,
};

String timeText(DateTime time) {
  final local = time.toLocal();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${dateText(local)} ${two(local.hour)}:${two(local.minute)}';
}

typedef _Lists = ({List<BackupInfo>? outside, List<BackupInfo> inside});

/// The backups in the folder of the user and inside the app.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  _Lists? _lists;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _load();
  }

  Future<void> _load() async {
    final app = context.app;
    await app.checkBackupFolder();
    Future<List<BackupInfo>?> read(Backups? place) async {
      if (place == null) return null;
      try {
        return await place.list();
      } on Exception {
        return null;
      }
    }

    final outside = await read(app.outsideBackups);
    final inside = await read(app.insideBackups) ?? const [];
    if (mounted) setState(() => _lists = (outside: outside, inside: inside));
  }

  Future<void> _backUp() async {
    final app = context.app;
    final done = await withProgress(context, context.t.makingBackup, (
      report,
      cancel,
    ) async {
      await app.backUp(BackupReason.manual, onProgress: report, cancel: cancel);
      return true;
    });
    if (!mounted) return;
    if (done ?? false) tell(context, context.t.backupMade);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final app = context.app;
    final lists = _lists;
    return Scaffold(
      appBar: AppBar(title: Text(t.backups)),
      body: ListenableBuilder(
        listenable: Listenable.merge([app.settings, app.backupState]),
        builder: (context, _) {
          final name = app.settings.backupFolderName;
          final outside = lists?.outside;
          return PageBody(
            children: [
              Text(t.backupsHelp),
              Heading(t.yourFolder),
              if (app.settings.backupFolder == null)
                NoteCard(
                  icon: Icons.folder_off_outlined,
                  text: isPhone ? t.backupAskPhone : t.backupAsk,
                )
              else if (app.backupState.value == BackupState.folderGone)
                NoteCard(
                  icon: Icons.folder_off_outlined,
                  text: t.backupFolderGone,
                  isWarning: true,
                )
              else
                Text(name ?? ''),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(onPressed: _backUp, child: Text(t.backUpNow)),
                  OutlinedButton(
                    onPressed: () async {
                      await selectBackupFolder(context);
                      if (mounted) await _load();
                    },
                    child: Text(t.selectFolder),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.ios_share),
                title: Text(t.exportAll),
                subtitle: Text(t.exportAllShort),
                onTap: () => go<void>(context, const ExportAllScreen()),
              ),
              if (lists == null) const LinearProgressIndicator(),
              if (outside != null)
                _BackupList(
                  title: t.backupsIn(name: name ?? t.yourFolder),
                  place: app.outsideBackups!,
                  backups: outside,
                  onDone: _load,
                ),
              if (lists != null)
                _BackupList(
                  title: t.backupsInside,
                  place: app.insideBackups,
                  backups: lists.inside,
                  onDone: _load,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BackupList extends StatelessWidget {
  const _BackupList({
    required this.title,
    required this.place,
    required this.backups,
    required this.onDone,
  });
  final String title;
  final Backups place;
  final List<BackupInfo> backups;
  final Future<void> Function() onDone;

  Future<void> _restore(BuildContext context, BackupInfo info) async {
    final t = context.t;
    final app = context.app;
    final empty = await isEmptyStore(app.store);
    if (!context.mounted) return;
    final mode = await choose(
      context,
      title: t.restoreTitle(date: timeText(info.made)),
      text: t.backupHolds(
        things: info.things,
        copies: info.copies,
        photos: info.photos.length,
      ),
      choices: [
        Choice(
          RestoreMode.bringBack,
          empty ? t.restoreIt : t.restoreBring,
          detail: empty ? null : t.restoreBringHelp,
          icon: Icons.settings_backup_restore,
        ),
        if (!empty)
          Choice(
            RestoreMode.match,
            t.restoreMatch,
            detail: t.restoreMatchHelp,
            icon: Icons.restore_page_outlined,
          ),
      ],
    );
    if (mode == null || !context.mounted) return;
    if (mode == RestoreMode.match) {
      final yes = await confirm(
        context,
        title: t.replaceAllTitle,
        text: t.replaceAllHelp,
        yes: t.replace,
      );
      if (!yes || !context.mounted) return;
    }
    final result = await withProgress(context, t.restoring, (
      report,
      cancel,
    ) async {
      if (!empty) {
        await app.backUp(BackupReason.beforeRestore, cancel: cancel);
      }
      cancel.check();
      return place.restore(
        info,
        app.store,
        app.photos,
        mode,
        onProgress: report,
        cancel: cancel,
      );
    });
    if (result == null || !context.mounted) return;
    final (change, missing) = result;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.restoreDone),
        content: Text(
          [
            if (change.isEmpty) t.mergeNothing,
            if (change.broughtBack > 0) t.restoredBack(n: change.broughtBack),
            if (change.changed > 0) t.restoredChanged(n: change.changed),
            if (change.trashed > 0) t.restoredTrashed(n: change.trashed),
            if (missing > 0) t.restoredMissing(n: missing),
          ].join('\n'),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.ok),
          ),
        ],
      ),
    );
    await onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Heading(title),
        if (backups.isEmpty) Text(t.noBackups, style: context.quiet),
        for (final info in backups)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(timeText(info.made)),
            subtitle: Text(
              '${reasonText(t, info.reason)} · '
              '${t.backupHolds(things: info.things, copies: info.copies, photos: info.photos.length)}',
            ),
            trailing: TextButton(
              onPressed: () => _restore(context, info),
              child: Text(t.restore),
            ),
          ),
      ],
    );
  }
}
