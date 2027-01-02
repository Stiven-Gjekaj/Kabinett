import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/services.dart';
import 'l10n/texts.dart';
import 'screens/import_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'widgets/ask.dart';
import 'widgets/scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await openApp(Services.open));
}

/// Opens the data and gives the app, or a page that tells the problem.
Future<Widget> openApp(Future<Services> Function() open) async {
  try {
    return KabinettApp(services: await open());
  } on Object catch (error) {
    final folder = await getApplicationSupportDirectory()
        .then((folder) => folder.path)
        .catchError((_) => '');
    return StartProblem(error: error, folder: folder);
  }
}

class KabinettApp extends StatefulWidget {
  const KabinettApp({super.key, required this.services});

  final Services services;

  @override
  State<KabinettApp> createState() => _KabinettAppState();
}

class _KabinettAppState extends State<KabinettApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _life;

  Services get _app => widget.services;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () => unawaited(_app.resume()),
      onPause: () => unawaited(_app.pause()),
    );
    unawaited(_app.resume());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  /// A photo goes to the open item. All other files are an import.
  Future<void> _dropped(DropDoneDetails drop) async {
    final context = _navigator.currentContext;
    if (context == null) return;
    for (final file in drop.files) {
      if (canImport(file.path)) return importFile(context, File(file.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = Platform.isAndroid || Platform.isIOS;
    return Scope(
      services: _app,
      child: ListenableBuilder(
        listenable: _app.settings,
        builder: (context, _) => MaterialApp(
          navigatorKey: _navigator,
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => context.t.appName,
          localizationsDelegates: Texts.localizationsDelegates,
          supportedLocales: Texts.supportedLocales,
          theme: kabinettTheme(Brightness.light),
          darkTheme: kabinettTheme(Brightness.dark),
          themeMode: switch (_app.settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          builder: isPhone
              ? null
              : (context, child) =>
                    DropTarget(onDragDone: _dropped, child: child!),
          home: const Shell(),
        ),
      ),
    );
  }
}

/// Tells why the data did not open. The app changes nothing in this state.
class StartProblem extends StatelessWidget {
  const StartProblem({super.key, required this.error, required this.folder});

  final Object error;
  final String folder;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: Texts.localizationsDelegates,
    supportedLocales: Texts.supportedLocales,
    theme: kabinettTheme(Brightness.light),
    darkTheme: kabinettTheme(Brightness.dark),
    home: Builder(
      builder: (context) {
        final t = Texts.of(context);
        final isNewer = error is NewerDatabaseException;
        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Text(t.appName, style: context.letters.headlineMedium),
                  const SizedBox(height: 16),
                  Text(isNewer ? t.startNewer : t.startFailed),
                  if (!isNewer) ...[
                    const SizedBox(height: 16),
                    SelectableText(
                      databaseProblem(t, error) ?? '$error',
                      style: context.quiet,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(t.startFolder),
                  SelectableText(folder, style: context.quiet),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
