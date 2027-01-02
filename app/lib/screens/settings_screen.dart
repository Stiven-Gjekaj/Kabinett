import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ai.dart';
import '../data/queries.dart';
import '../data/services.dart';
import '../platform/secrets.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'backup_screen.dart';
import 'devices_screen.dart';
import 'export_screen.dart';
import 'import_screen.dart';
import 'keys_screen.dart';
import 'trash_screen.dart';
import 'type_editor_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final settings = context.app.settings;
    Widget entry(
      IconData icon,
      String title,
      VoidCallback onTap, {
      String? detail,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: detail == null ? null : Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    void open(Widget screen) => go<void>(context, screen);
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => PageBody(
          children: [
            Heading(t.yourData),
            entry(
              Icons.devices_outlined,
              t.devices,
              () => open(const DevicesScreen()),
              detail: t.devicesShort,
            ),
            entry(
              Icons.settings_backup_restore,
              t.backups,
              () => open(const BackupScreen()),
              detail: settings.backupFolderName ?? t.noFolderYet,
            ),
            entry(
              Icons.file_open_outlined,
              t.importFile,
              () => importAnything(context),
              detail: t.welcomeImport,
            ),
            entry(
              Icons.ios_share,
              t.exportAll,
              () => open(const ExportAllScreen()),
              detail: t.exportAllShort,
            ),
            entry(
              Icons.delete_outline,
              t.trash,
              () => open(const TrashScreen()),
            ),
            entry(
              Icons.storage_outlined,
              t.storage,
              () => open(const _StorageScreen()),
            ),
            Heading(t.appearance),
            Sideways(
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: '', label: Text(t.themeSystem)),
                  ButtonSegment(value: 'light', label: Text(t.themeLight)),
                  ButtonSegment(value: 'dark', label: Text(t.themeDark)),
                ],
                selected: {settings.theme ?? ''},
                onSelectionChanged: (now) =>
                    settings.theme = now.single.isEmpty ? null : now.single,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.payments_outlined),
              title: Text(t.currency),
              subtitle: Text(settings.currency),
              trailing: const Icon(Icons.expand_more),
              onTap: () async {
                final code = await askCurrency(context, settings.currency);
                if (code != null) settings.currency = code;
              },
            ),
            Heading(t.addingItems),
            entry(
              Icons.tune,
              t.types,
              () => open(const _TypesScreen()),
              detail: t.typesShort,
            ),
            entry(
              Icons.key_outlined,
              t.lookupKeys,
              () => open(const KeysScreen()),
            ),
            entry(
              Icons.auto_awesome_outlined,
              t.aiHelper,
              () => open(const AiScreen()),
              detail: settings.aiProvider == 'off'
                  ? t.aiOff
                  : AiClient.placeOf(settings),
            ),
            Heading(t.about),
            entry(
              Icons.shield_outlined,
              t.privacy,
              () => open(const _PrivacyScreen()),
            ),
            entry(
              Icons.info_outline,
              t.aboutApp,
              () => open(const _AboutScreen()),
              detail: t.versionIs2(version: appVersion),
            ),
          ],
        ),
      ),
    );
  }
}

/// The types on this device. The editor opens from here.
class _TypesScreen extends StatelessWidget {
  const _TypesScreen();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.types),
        actions: [
          IconButton(
            tooltip: t.makeOwnType,
            icon: const Icon(Icons.add),
            onPressed: () => goOver<TypeDef>(context, const TypeEditorScreen()),
          ),
        ],
      ),
      body: Live(
        stream: context.library.watchTypes,
        builder: (context, types) => types.isEmpty
            ? Empty(icon: Icons.tune, title: t.noTypes, text: t.noTypesHelp)
            : ListView(
                children: [
                  for (final type in types)
                    ListTile(
                      leading: Icon(typeIcon(type.icon)),
                      title: Text(type.name),
                      subtitle: Text(
                        t.fieldsCount(
                          n:
                              type.visibleThingFields.length +
                              type.visibleCopyFields.length,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          goOver<void>(context, TypeEditorScreen(type: type)),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The AI helper. It is off until the user selects a provider.
class AiScreen extends StatefulWidget {
  const AiScreen({super.key});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  bool _hasKey = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _readKey();
  }

  Future<void> _readKey() async {
    final key = await context.app.secrets.read(aiKeyName);
    if (mounted) setState(() => _hasKey = (key ?? '').isNotEmpty);
  }

  Future<void> _setKey() async {
    final t = context.t;
    final secrets = context.app.secrets;
    final host = switch (context.app.settings.aiProvider) {
      'openai' => 'api.openai.com',
      _ => 'api.anthropic.com',
    };
    final key = await askText(
      context,
      title: t.aiKey,
      label: t.key,
      help: t.keyHelp(host: host),
      secret: true,
      mayBeEmpty: true,
    );
    if (key == null || !mounted) return;
    await tryTo(
      context,
      () => secrets.write(aiKeyName, key.trim().isEmpty ? null : key.trim()),
    );
    if (mounted) await _readKey();
  }

  Future<void> _provider(String provider) async {
    final app = context.app;
    if (provider == app.settings.aiProvider) return;
    // A key of one provider must never go to the other one.
    await tryTo(context, () async {
      await app.secrets.write(aiKeyName, null);
      app.settings
        ..aiModel = ''
        ..aiProvider = provider;
    });
    if (mounted) await _readKey();
  }

  Future<void> _model() async {
    final t = context.t;
    final app = context.app;
    final models = await withProgress(
      context,
      t.loading,
      (_, _) => AiClient(app.settings, app.secrets).models(),
      canStop: false,
    );
    if (models == null || !mounted) return;
    if (models.isEmpty) return tell(context, t.noModels);
    final picked = await pickOptions(
      context,
      title: t.model,
      options: models,
      selected: {app.settings.aiModel},
    );
    if (picked != null && picked.isNotEmpty) {
      app.settings.aiModel = picked.single;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final settings = context.app.settings;
    return Scaffold(
      appBar: AppBar(title: Text(t.aiHelper)),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final provider = settings.aiProvider;
          final needsKey = provider == 'anthropic' || provider == 'openai';
          return PageBody(
            children: [
              Text(t.aiHelp),
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: provider,
                onChanged: (now) => _provider(now!),
                child: Column(
                  children: [
                    for (final (value, title, detail) in [
                      ('off', t.off, null),
                      ('anthropic', 'Claude (Anthropic)', t.aiPaid),
                      ('openai', 'OpenAI', t.aiPaid),
                      ('ollama', 'Ollama', t.aiOllama),
                    ])
                      RadioListTile(
                        contentPadding: EdgeInsets.zero,
                        value: value,
                        title: Text(title),
                        subtitle: detail == null ? null : Text(detail),
                      ),
                  ],
                ),
              ),
              if (needsKey) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.aiKey),
                  subtitle: Text(_hasKey ? t.keySaved : t.keyMissing),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: _setKey,
                ),
                Text(t.aiKeeps, style: context.quiet),
              ],
              if (provider == 'ollama')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.address),
                  subtitle: Text(settings.aiAddress),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    final address = await askText(
                      context,
                      title: t.address,
                      label: t.address,
                      initial: settings.aiAddress,
                      help: t.ollamaHelp,
                    );
                    if (address != null) settings.aiAddress = address;
                  },
                ),
              if (provider != 'off')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.model),
                  subtitle: Text(
                    settings.aiModel.isNotEmpty
                        ? settings.aiModel
                        : provider == 'anthropic'
                        ? defaultClaudeModel
                        : t.selectModel,
                  ),
                  trailing: const Icon(Icons.expand_more),
                  onTap: _model,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StorageScreen extends StatefulWidget {
  const _StorageScreen();

  @override
  State<_StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<_StorageScreen> {
  Future<(int, int, int, int)>? _sizes;

  Future<(int, int, int, int)> _read(Services app) async {
    final counts = await app.library.counts();
    var bytes = 0;
    await for (final each in app.root.list(recursive: true)) {
      final stat = await each.stat();
      if (stat.type.toString() == 'file') bytes += stat.size;
    }
    return (counts.$1, counts.$2, counts.$3, bytes);
  }

  Future<void> _clean() async {
    final t = context.t;
    final app = context.app;
    final done = await withProgress(context, t.cleaning, (_, _) async {
      await app.photos.removeUnused(app.store);
      await app.store.compactHistory();
      return true;
    }, canStop: false);
    if (!mounted) return;
    if (done ?? false) tell(context, t.cleaned);
    setState(() => _sizes = _read(app));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    _sizes ??= _read(context.app);
    return Scaffold(
      appBar: AppBar(title: Text(t.storage)),
      body: FutureBuilder(
        future: _sizes,
        builder: (context, found) {
          final sizes = found.data;
          if (sizes == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (things, copies, photos, bytes) = sizes;
          return PageBody(
            children: [
              Text(
                t.backupHolds(things: things, copies: copies, photos: photos),
              ),
              Text(t.storageUsed(size: (bytes / 1000000).toStringAsFixed(1))),
              const SizedBox(height: 20),
              Text(t.cleanHelp),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: _clean,
                  child: Text(t.cleanUp),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PrivacyScreen extends StatelessWidget {
  const _PrivacyScreen();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.privacy)),
      body: PageBody(
        children: [
          Text(t.privacyShort, style: context.letters.titleMedium),
          for (final (title, text) in [
            (t.privacyLookupTitle, t.privacyLookup),
            (t.gallery, t.galleryPrivacy),
            (t.devices, t.privacySync),
            (t.aiHelper, t.privacyAi),
            (t.photos, t.privacyPhotos),
            (t.backups, t.privacyBackups),
          ]) ...[Heading(title), Text(text)],
        ],
      ),
    );
  }
}

class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.aboutApp)),
      body: PageBody(
        children: [
          Text(t.appName, style: context.letters.headlineMedium),
          Text(t.versionIs2(version: appVersion), style: context.quiet),
          const SizedBox(height: 16),
          Text(t.aboutText),
          const SizedBox(height: 12),
          Text(t.notOfficial),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => openLink(
                  context,
                  Uri.https('github.com', '/$appRepository/releases'),
                ),
                child: Text(t.lookForUpdate),
              ),
              OutlinedButton(
                onPressed: () => openLink(
                  context,
                  Uri.https('github.com', '/$appRepository'),
                ),
                child: Text(t.sourceCode),
              ),
              OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: t.appName,
                  applicationVersion: appVersion,
                ),
                child: Text(t.licenses),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
