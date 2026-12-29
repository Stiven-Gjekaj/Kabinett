// One half of a sync between two real app instances.
//
// Start it two times at the same moment, on two devices of one computer or
// of one Wi-Fi:
//   --dart-define=role=host
//   --dart-define=role=guest --dart-define=address=127.0.0.1:47820
// `meet` is a folder that both can open. It holds only what the test
// compares, and the app does not read it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/platform/secrets.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'support.dart';

const _role = String.fromEnvironment('role');
const _meet = String.fromEnvironment('meet');
const _address = String.fromEnvironment('address');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final t = texts;
  final isHost = _role == 'host';

  File note(String name) => File(p.join(_meet, name));
  Future<void> leave(String name, String text) async {
    final part = File('${note(name).path}.part');
    await part.writeAsString(text, flush: true);
    await part.rename(note(name).path);
  }

  Future<void> until(
    WidgetTester tester,
    String what,
    Future<bool> Function() fits, {
    int seconds = 60,
  }) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (!await fits()) {
      if (DateTime.now().isAfter(end)) throw TestFailure('No $what');
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<String> read(WidgetTester tester, String name) async {
    await until(
      tester,
      'note $name',
      () async => note(name).existsSync(),
      seconds: 180,
    );
    return note(name).readAsString();
  }

  testWidgets(
    'two app instances link and stay the same',
    (tester) async {
      final root = await Directory.systemTemp.createTemp('kabinett-pair');
      addTearDown(() => root.delete(recursive: true));
      addTearDown(() => picture(tester, Directory(_meet), 'end-$_role'));
      final app = await Services.open(
        root: root,
        secrets: MemorySecrets(),
        transport: NoNetwork(),
      );
      app.settings.deviceName = isHost ? 'First device' : 'Second device';
      final type = app.builtInTypes.firstWhere(
        (type) => type.name == 'Anything',
      );
      final library = app.library;
      await library.installType(type);
      final shelf = await library.addCollection(type, 'Shelf of the $_role');
      final photo = await app.photos.add(drawnPhoto(isHost ? 1 : 2));
      final own = await library.addThing(shelf, {
        type.title: 'Item of the $_role',
      });
      await library.addPhoto(own, RecordKind.thing, photo);
      await showApp(tester, app);

      Future<Set<String>> titles() async => {
        for (final row in await app.db.queryThings(const ThingQuery()).get())
          row.title,
      };

      // Link the two with the six digits.
      await tap(tester, find.text(t.more).last);
      await tap(tester, find.text(t.settings));
      await tap(tester, find.text(t.devices));
      if (isHost) {
        await tap(tester, find.text(t.showCode));
        await waitFor(tester, find.text(t.codeTime));
        await leave('open', '${app.sync.listeningPort}');
      } else {
        await read(tester, 'open');
        await tap(tester, find.text(t.noCameraLink));
        await waitFor(tester, find.text(t.typeAddress));
        final end = DateTime.now().add(const Duration(seconds: 10));
        while (app.sync.near.isEmpty && DateTime.now().isBefore(end)) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        debugPrint('PAIR discovery found ${app.sync.near.length} device');
        await tap(tester, find.text(t.typeAddress));
        await write(
          tester,
          find.widgetWithText(TextField, t.address),
          _address,
        );
        await tap(tester, find.text(t.next));
      }
      await waitFor(
        tester,
        find.text(t.digitsSame),
        limit: const Duration(seconds: 60),
      );
      final digits = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data ?? '')
          .singleWhere(RegExp(r'^\d{3} \d{3}$').hasMatch);
      await leave('digits-$_role', digits);
      expect(await read(tester, 'digits-${isHost ? 'guest' : 'host'}'), digits);
      await tap(tester, find.text(t.digitsSame));

      // Both have the items and the photos of both.
      await until(tester, 'items of the two', () async {
        return (await titles()).length == 2;
      });
      await until(tester, 'photos of the two', () async {
        final photos = await app.db.select(app.db.photos).get();
        return photos.length == 2 &&
            photos.every((e) => app.photos.has(e.hash));
      });
      await leave('same-$_role', 'yes');
      await read(tester, 'same-${isHost ? 'guest' : 'host'}');

      // Each side makes one edit, and the other side measures the time.
      for (final writer in ['host', 'guest']) {
        final name = 'Edit of the $writer';
        if (writer == _role) {
          await settle(tester, 1000);
          await leave(
            'edit-$writer',
            '${DateTime.now().microsecondsSinceEpoch}',
          );
          await library.editThing(own, {type.title: name});
          await read(tester, 'got-$writer');
        } else {
          await until(
            tester,
            'edit of the $writer',
            () async => (await titles()).contains(name),
          );
          final now = DateTime.now().microsecondsSinceEpoch;
          final start = int.parse(await read(tester, 'edit-$writer'));
          debugPrint(
            'PAIR edit of the $writer took ${(now - start) ~/ 1000} ms',
          );
          expect(now - start, lessThan(5000000));
          await leave('got-$writer', 'yes');
        }
      }

      // A removed device gets no new data.
      if (isHost) {
        final peer = (await app.sync.peers()).single;
        await app.sync.remove(peer.device);
        await library.addThing(shelf, {type.title: 'After the removal'});
        await settle(tester, 500);
        expect(await app.sync.peers(), isEmpty);
        await leave('removed', 'yes');
        await read(tester, 'checked');
      } else {
        await read(tester, 'removed');
        await settle(tester, 8000);
        expect(await titles(), isNot(contains('After the removal')));
        expect(await titles(), hasLength(2));
        await leave('checked', 'yes');
      }
      await tester.pumpWidget(const SizedBox());
      await app.close();
    },
    timeout: const Timeout(Duration(minutes: 6)),
    skip: _role.isEmpty,
  );
}
