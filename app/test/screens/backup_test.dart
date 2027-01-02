import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/screens/backup_screen.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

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
    await showApp(tester, app);
    final context = tester.element(find.byType(Scaffold).first);
    expect(context.app, same(app));
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
    await settle(tester, 1500);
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
