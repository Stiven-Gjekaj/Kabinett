import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/queries.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/home_screen.dart';
import 'package:kabinett/screens/set_screen.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Future<(Services, String, String)> lamp(WidgetTester tester) async {
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    final thing = await app.library.addThing(id, {'name': 'Lamp'});
    await showApp(tester, app);
    return (app, id, thing);
  }

  testWidgets('a live view tells no answer from an answer of null', (
    tester,
  ) async {
    final answers = StreamController<String?>();
    addTearDown(answers.close);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Live<String?>(
          stream: () => answers.stream,
          waiting: const Text('waiting'),
          builder: (_, data) => Text(data ?? 'gone'),
        ),
      ),
    );
    expect(find.text('waiting'), findsOneWidget);
    answers.add('here');
    await settle(tester, 100);
    expect(find.text('here'), findsOneWidget);
    answers.add(null);
    await settle(tester, 100);
    expect(find.text('gone'), findsOneWidget);
  });

  testWidgets('an item or a collection that is gone says so', (tester) async {
    await phone(tester);
    final (app, id, thing) = await lamp(tester);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text('Lamp'));
    await app.store.write([Edit.delete(RecordKind.thing, thing)]);
    await settle(tester);
    expect(find.text(t.itemGone), findsOneWidget);
    await tap(tester, find.byType(BackButton));

    await app.store.write([Edit.delete(RecordKind.collection, id)]);
    await settle(tester);
    expect(find.text(t.collectionGone), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a deleted collection of the sidebar gives Home', (tester) async {
    await wide(tester);
    final (app, _, _) = await lamp(tester);
    await tap(
      tester,
      find.descendant(
        of: find.byType(ListView).first,
        matching: find.text('Alpha'),
      ),
    );
    await tap(tester, find.byTooltip(t.more));
    await tap(tester, find.text(t.deleteCollection));
    await tap(tester, find.widgetWithText(FilledButton, t.delete));
    await settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await app.library.collectionCards(), isEmpty);
  });

  for (final isWide in [false, true]) {
    testWidgets('a deleted item comes back with Undo, wide: $isWide', (
      tester,
    ) async {
      await (isWide ? wide : phone)(tester);
      final (app, _, thing) = await lamp(tester);
      await tap(
        tester,
        find.descendant(
          of: find.byType(HomeScreen),
          matching: find.text('Alpha'),
        ),
      );
      await tap(tester, find.text('Lamp'));
      await tap(tester, find.byTooltip(t.more).last);
      await tap(tester, find.text(t.delete));
      await settle(tester);
      expect(await app.library.thing(thing), isNull);
      expect(find.text(t.itemGone), findsNothing);
      await tap(tester, find.text(t.undo));
      await settle(tester);
      expect(await app.library.thing(thing), isNotNull);
    });
  }

  testWidgets('a deleted set goes back to the list of sets', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    final set = newId();
    await app.store.write([
      Edit(RecordKind.set, set, {'owner': id, 'name': 'Series'}),
    ]);
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text(t.sets));
    await tap(tester, find.text('Series'));
    await tap(tester, find.byTooltip(t.more));
    await tap(tester, find.text(t.delete));
    await tap(tester, find.widgetWithText(FilledButton, t.delete));
    await settle(tester);
    expect(find.byType(SetScreen), findsNothing);
    expect(find.text('Series'), findsNothing);
    expect(find.text(t.sets), findsOneWidget);
  });
}
