import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/add_screen.dart';
import 'package:kabinett/screens/collection_screen.dart';
import 'package:kabinett/screens/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Future<(Services, String, String)> two(WidgetTester tester) async {
    final app = await newApp(tester);
    final first = await app.library.addCollection(plainType, 'Alpha');
    final second = await app.library.addCollection(plainType, 'Beta');
    return (app, first, second);
  }

  Finder cover(String name) =>
      find.descendant(of: find.byType(HomeScreen), matching: find.text(name));

  Finder side(String name) => find.descendant(
    of: find.byType(ListView).first,
    matching: find.text(name),
  );

  bool isMarked(WidgetTester tester, String name) =>
      tester.widget<Text>(side(name)).style?.fontWeight == FontWeight.w500;

  String? collectionOfForm(WidgetTester tester) =>
      tester.widget<AddScreen>(find.byType(AddScreen)).collectionId;

  testWidgets('Add in the bar uses the collection on the screen', (
    tester,
  ) async {
    await phone(tester);
    final (app, _, beta) = await two(tester);
    await showApp(tester, app);

    await tap(tester, cover('Beta'));
    await tap(tester, inBar(t.add));
    await settle(tester);
    await write(tester, field('Name *'), 'Lamp');
    await tap(tester, find.text(t.save));
    await settle(tester);
    final thing = await app.db.select(app.db.things).getSingle();
    expect(thing.collectionId, beta);

    // The page of an item belongs to the collection below it.
    await tap(tester, find.text('Lamp'));
    await tap(tester, inBar(t.add));
    await settle(tester);
    expect(collectionOfForm(tester), beta);
    await back(tester);

    // After Back to Home no collection is open.
    await back(tester);
    await back(tester);
    expect(find.byType(CollectionScreen), findsNothing);
    await tap(tester, inBar(t.add));
    await settle(tester);
    expect(collectionOfForm(tester), isNull);
  });

  testWidgets('the sidebar follows a collection that Home opened', (
    tester,
  ) async {
    await wide(tester);
    final (app, alpha, beta) = await two(tester);
    await showApp(tester, app);
    expect(isMarked(tester, t.home), isTrue);

    await tap(tester, cover('Beta'));
    await settle(tester);
    expect(isMarked(tester, 'Beta'), isTrue);
    expect(isMarked(tester, t.home), isFalse);
    await tap(tester, side(t.addItem));
    await settle(tester);
    expect(collectionOfForm(tester), beta);
    await back(tester);

    await back(tester);
    expect(isMarked(tester, t.home), isTrue);
    expect(isMarked(tester, 'Beta'), isFalse);

    await tap(tester, side('Alpha'));
    await settle(tester);
    expect(isMarked(tester, 'Alpha'), isTrue);
    await tap(tester, side(t.addItem));
    await settle(tester);
    expect(collectionOfForm(tester), alpha);
  });

  testWidgets('without an open collection, the form starts with the last one', (
    tester,
  ) async {
    await phone(tester);
    final (app, _, beta) = await two(tester);
    await showApp(tester, app);
    await tap(tester, cover('Beta'));
    await tap(tester, inBar(t.add));
    await write(tester, field('Name *'), 'Lamp');
    await tap(tester, find.text(t.save));
    await settle(tester);

    await tap(tester, inBar(t.home));
    await tap(tester, inBar(t.add));
    await write(tester, field('Name *'), 'Pen');
    await tap(tester, find.text(t.save));
    await settle(tester);
    final things = await app.db.select(app.db.things).get();
    expect([for (final thing in things) thing.collectionId], [beta, beta]);
  });
}
