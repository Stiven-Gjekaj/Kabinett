import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/backup_screen.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Future<void> showBackups(WidgetTester tester, Services app) async {
    await showApp(tester, app);
    final context = tester.element(find.byType(Scaffold).first);
    expect(context.app, same(app));
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
    await settle(tester, 1500);
  }

  /// A folder of the user that permits no write until [repair].
  Future<(Services, void Function() repair)> locked(WidgetTester tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final outside = Directory('${app.root.path}/outside')..createSync();
    Process.runSync('chmod', ['555', outside.path]);
    void repair() => Process.runSync('chmod', ['755', outside.path]);
    addTearDown(repair);
    app.settings
      ..backupFolder = outside.path
      ..backupFolderName = 'outside';
    await app.library.addCollection(plainType, 'Alpha');
    return (app, repair);
  }

  testWidgets(
    'a failed backup in the folder of the user stays visible until one works',
    (tester) async {
      final (app, repair) = await locked(tester);
      for (var i = 0; i < 3; i++) {
        await app.dailyBackup();
        expect(app.backupState.value, BackupState.failed);
      }
      expect(await app.insideBackups.list(), hasLength(1));
      await showApp(tester, app);
      expect(find.text(t.backupOutsideFailed), findsOneWidget);

      repair();
      await app.checkBackupFolder();
      expect(app.backupState.value, BackupState.failed);
      await app.backUp(BackupReason.manual);
      await app.dailyBackup();
      expect(app.backupState.value, BackupState.good);
      await settle(tester);
      expect(find.text(t.backupOutsideFailed), findsNothing);
    },
    skip: Platform.isWindows,
  );

  testWidgets('the next start makes the outside backup that did not work', (
    tester,
  ) async {
    final (app, repair) = await locked(tester);
    await app.dailyBackup();
    await app.close();
    repair();
    final again = await openServices(app.root);
    await again.dailyBackup();
    expect(again.backupState.value, BackupState.good);
    expect(await again.outsideBackups!.list(), hasLength(1));
    expect(await again.insideBackups.list(), hasLength(1));
    await again.close();
  }, skip: Platform.isWindows);

  testWidgets('a backup that did not work does not say that it is complete', (
    tester,
  ) async {
    final (app, _) = await locked(tester);
    await showBackups(tester, app);
    await tap(tester, find.text(t.backUpNow));
    await waitFor(tester, find.text(t.backupOutsideFailed));
    await settle(tester, 1500);
    expect(find.text(t.backupOutsideFailed), findsWidgets);
    expect(find.text(t.backupMade), findsNothing);
  }, skip: Platform.isWindows);

  testWidgets('a backup that the user stops does not say that it is complete', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(plainType, 'Alpha');
    await showBackups(tester, app);
    final inside = (await app.insideBackups.list()).length;
    // A backup waits for an open transaction, so the test can stop it.
    final gate = Completer<void>();
    final open = app.db.transaction(() => gate.future);
    await tester.tap(find.text(t.backUpNow));
    await waitFor(tester, find.text(t.cancel));
    await tester.tap(find.text(t.cancel), warnIfMissed: false);
    gate.complete();
    await open;
    await settle(tester, 1500);
    expect(await app.insideBackups.list(), hasLength(inside));
    expect(app.backupState.value, BackupState.noFolder);
    expect(find.text(t.backupMade), findsNothing);
  });

  testWidgets('the oldest backup in the list can come back', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(
      plainType.copyWith(id: newId()),
      'Alpha',
    );
    final lost = await app.library.addThing(id, {'name': 'Lost'});
    final hash = await app.photos.add(drawnPhoto(1));
    await app.library.addPhoto(lost, RecordKind.thing, hash);
    for (var i = 0; i < keptBackups; i++) {
      await app.backUp(BackupReason.manual);
      if (i == 0) await app.photos.remove(await app.store.purge([lost]));
    }
    await showBackups(tester, app);
    final last = find.text(t.restore, skipOffstage: false).last;
    await tester.ensureVisible(last);
    await tap(tester, last);
    await tap(tester, find.text(t.restoreBring));
    await waitFor(tester, find.text(t.restoreDone));
    final thing = await app.db.select(app.db.things).getSingle();
    expect(thing.title, 'Lost');
    expect(app.photos.has(hash), isTrue);
  });
}
