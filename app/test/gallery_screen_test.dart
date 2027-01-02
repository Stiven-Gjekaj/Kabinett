import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/gallery_client.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/gallery_screen.dart';
import 'package:kabinett/screens/set_screen.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';

const _typeId = '11111111-2222-4333-8444-555555555555';

final _type = TypeDef.fromJson({
  'formatVersion': 1,
  'id': _typeId,
  'version': 1,
  'name': 'Lamps',
  'card': {'title': 'name'},
  'thingFields': [
    {'key': 'name', 'label': 'Name', 'kind': 'text'},
  ],
  'copyFields': <Object?>[],
});

Map<String, Object?> _entry(
  GalleryKind kind,
  String id,
  String path,
  int version,
) => {
  'kind': kind.id,
  'id': id,
  'version': version,
  'name': 'In the gallery',
  'path': path,
  'sha256': '0' * 64,
  'bytes': 10,
};

void main() {
  late String? copied;
  setUp(() => copied = null);

  /// Opens the services with a saved copy of the gallery.
  Future<Services> open(
    WidgetTester tester,
    List<Map<String, Object?>> Function(String checklistId) entries,
  ) async {
    // A list makes only the rows that are on the screen.
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final app = await openServices(tester);
    await tester.runAsync(() async {
      await app.library.installType(_type);
      final collection = await app.library.addCollection(_type, 'Mine');
      final set = await app.library.addSet(
        collection,
        'Old lamps',
        entries: entriesFromText('1 First\n2 Second'),
      );
      await File('${app.root.path}/gallery').writeAsString(
        jsonEncode({
          'galleryVersion': 1,
          'entries': entries(Library.checklistIdOf(set)),
        }),
      );
    });
    return app;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Shows one button that publishes the set.
  Future<void> publish(WidgetTester tester, Services app) async {
    final list = await tester.runAsync(() async {
      final set = await app.db.select(app.db.sets).getSingle();
      return app.library.checklistOf(set.id);
    });
    await showScreen(
      tester,
      app,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => publishChecklist(context, list!),
          child: const Text('go'),
        ),
      ),
    );
    await tap(tester, find.text('go'));
  }

  final send = find.widgetWithText(FilledButton, texts.openGitHub);

  testWidgets('a set that is not in the gallery makes a new file', (
    tester,
  ) async {
    final app = await open(tester, (_) => []);
    await publish(tester, app);
    expect(find.text('checklists/old-lamps.json'), findsOneWidget);
    expect(find.text(texts.whatChanged), findsNothing);
    await tap(tester, send);
    expect(copied, isNull);
    expect(find.textContaining('/new/main'), findsOneWidget);
  });

  testWidgets('a set that is in the gallery makes a new version', (
    tester,
  ) async {
    final app = await open(
      tester,
      (id) => [_entry(GalleryKind.checklist, id, 'checklists/a.json', 4)],
    );
    await publish(tester, app);
    expect(find.text('checklists/a.json'), findsOneWidget);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(
      find.widgetWithText(TextField, texts.whatChanged),
      'One more lamp.',
    );
    await tester.pump();
    await tap(tester, send);
    await tap(tester, find.widgetWithText(FilledButton, texts.openGitHub).last);
    final list = Checklist.parse(copied!);
    expect(list.version, 5);
    expect(list.notes, 'One more lamp.');
    expect(list.entries, hasLength(2));
    final page = GalleryClient.links.update('checklists/a.json');
    expect(find.textContaining('$page'), findsOneWidget);
  });

  testWidgets('"Update my file" leads to the new version', (tester) async {
    final app = await open(
      tester,
      (id) => [
        _entry(GalleryKind.type, _typeId, 'types/b.json', 7),
        _entry(GalleryKind.checklist, id, 'checklists/a.json', 4),
      ],
    );
    for (final (kind, path) in [
      (GalleryKind.type, 'types/b.json'),
      (GalleryKind.checklist, 'checklists/a.json'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await showScreen(tester, app, GalleryScreen(kind: kind));
      await tap(tester, find.text('In the gallery'));
      await tap(tester, find.text(texts.updateMine));
      expect(find.text(path), findsOneWidget);
      expect(find.text(texts.whatChanged), findsOneWidget);
    }
  });
}
