// The full run that each platform must pass: create, edit, export, and
// restore.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/platform/secrets.dart';
import 'package:kabinett/screens/import_screen.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'support.dart';

Future<Map<String, int>> _counts(Services app) async => {
  for (final table in const ['collections', 'things', 'copies', 'photos'])
    table:
        (await app.db
                .customSelect('SELECT count(*) AS n FROM $table WHERE alive')
                .getSingle())
            .read('n'),
};

const _pictures = String.fromEnvironment('pictures');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final t = texts;

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('create, edit, export, and restore', (tester) async {
    final root = await Directory.systemTemp.createTemp('kabinett-flow');
    addTearDown(() => root.delete(recursive: true));
    if (_pictures.isNotEmpty) {
      addTearDown(() => picture(tester, Directory(_pictures), 'flow-end'));
    }
    final outside = await Directory(p.join(root.path, 'outside')).create();
    var app = await openServices(Directory(p.join(root.path, 'one')));
    app.settings
      ..backupFolder = outside.path
      ..backupFolderName = 'outside'
      ..askedForFolder = true;
    // A phone has a folder address of the system and not a path.
    final hasPath = !Platform.isAndroid && !Platform.isIOS;
    if (!hasPath) app.settings.backupFolder = null;
    final type = app.builtInTypes.first;

    // Create.
    await showApp(tester, app);
    await tap(tester, find.text(t.startCollection));
    await write(tester, field(t.searchTypes), type.name);
    await settle(tester);
    await tap(tester, find.widgetWithText(ListTile, type.name));
    await write(tester, field(t.name), 'My shelf');
    await tap(tester, find.text(t.make));
    await waitFor(tester, find.text('My shelf'));
    await tap(tester, find.byType(FloatingActionButton));
    final title = type.thingField(type.title)!.label;
    await write(tester, find.widgetWithText(TextField, '$title *'), 'Lamp');
    await tap(tester, find.text(t.save));
    await waitFor(tester, find.text('Lamp'));
    final thing = await app.db.select(app.db.things).getSingle();
    await app.library.addPhoto(
      thing.id,
      RecordKind.thing,
      await app.photos.add(drawnPhoto(1)),
    );

    // Edit.
    // A narrow screen opens a new item at once. A wide one shows the list.
    await settle(tester, 1000);
    if (find.byTooltip(t.addPhoto).hitTestable().evaluate().isEmpty) {
      await tap(tester, find.text('Lamp'));
      await waitFor(tester, find.byTooltip(t.addPhoto));
    }
    await tap(tester, find.byTooltip(t.more).last);
    await tap(tester, find.text(t.editAll));
    await write(
      tester,
      find.widgetWithText(TextField, '$title *'),
      'Blue lamp',
    );
    await tap(tester, find.text(t.save));
    await waitFor(tester, find.text('Blue lamp'));
    const wanted = {'collections': 1, 'things': 1, 'copies': 1, 'photos': 1};
    expect(await _counts(app), wanted);

    // Export, then import into an empty app.
    final file = File(p.join(root.path, 'all.kabinett'));
    await exportBundle(
      app.store,
      app.photos,
      file,
      work: app.work,
      sodium: app.sodium,
      password: 'correct horse',
    );
    await app.backUp(BackupReason.manual);
    await tester.pumpWidget(const SizedBox());
    await app.close();

    app = await openServices(Directory(p.join(root.path, 'two')));
    await showApp(tester, app);
    final done = importFile(tester.element(find.text(t.startCollection)), file);
    await waitFor(tester, field(t.password));
    await write(tester, field(t.password), 'wrong');
    await tap(tester, find.text(t.open));
    await waitFor(tester, find.text(t.wrongPassword));
    await write(tester, field(t.password), 'correct horse');
    await tap(tester, find.text(t.open));
    await waitFor(tester, find.text(t.joinIt));
    await tap(tester, find.text(t.joinIt));
    await settle(tester, 1500);
    await done;
    expect(await _counts(app), wanted);
    await waitFor(tester, find.text('My shelf'));
    await tester.pumpWidget(const SizedBox());
    await app.close();

    // Restore a backup into a new install.
    if (hasPath) {
      app = await openServices(Directory(p.join(root.path, 'three')));
      app.settings
        ..backupFolder = outside.path
        ..backupFolderName = 'outside'
        ..askedForFolder = true;
    } else {
      // The backup inside the app is the only one without a folder.
      await Directory(p.join(root.path, 'two')).delete(recursive: true);
      app = await openServices(Directory(p.join(root.path, 'one')));
      await app.store.write([
        Edit.delete(
          RecordKind.collection,
          (await app.db.select(app.db.collections).getSingle()).id,
        ),
      ]);
    }
    await showApp(tester, app);
    await tap(tester, find.text(t.restoreBackup));
    // The app can make a new backup when it starts. The full one is older.
    await tap(tester, find.text(t.restore).last);
    await tap(tester, find.text(hasPath ? t.restoreIt : t.restoreBring));
    await waitFor(tester, find.text(t.restoreDone));
    await tap(tester, find.text(t.ok));
    expect(await _counts(app), wanted);
    final photo = await app.db.select(app.db.photos).getSingle();
    expect(app.photos.has(photo.hash), isTrue);
    await tester.pumpWidget(const SizedBox());
    await app.close();
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('the secure storage keeps and erases a key', (tester) async {
    final secrets = PlatformSecrets();
    const name = 'integration-test';
    await secrets.write(name, 'value of the test');
    expect(await PlatformSecrets().read(name), 'value of the test');
    await secrets.write(name, null);
    expect(await secrets.read(name), isNull);
  });
}
