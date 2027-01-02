import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/l10n/texts.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  /// An item on a phone with a database that takes no more changes.
  Future<(Services, String)> full(WidgetTester tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    await app.library.addThing(id, {'name': 'Lamp', 'maker': 'Ada'});
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    await app.db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON registers '
      "BEGIN SELECT RAISE(ABORT, 'disk is full'); END",
    );
    return (app, id);
  }

  Future<void> seeProblem(WidgetTester tester) async {
    expect(find.text(t.didNotWork), findsOneWidget);
    await tap(tester, find.text(t.ok));
  }

  testWidgets('a change of an item that fails says so', (tester) async {
    await full(tester);
    await tap(tester, find.text('Lamp'));
    await tap(tester, find.byTooltip(t.more));
    await tap(tester, find.text(t.putOnWishlist));
    await seeProblem(tester);

    await tap(tester, find.text('Ada'));
    await write(tester, field('Maker'), 'Bo');
    await tap(tester, find.text(t.save));
    await seeProblem(tester);

    await tap(tester, find.text(t.addCopy));
    await seeProblem(tester);

    await tap(tester, find.byTooltip(t.copyMenu(n: 1)));
    await tap(tester, find.text(t.deleteCopy));
    await seeProblem(tester);
  });

  testWidgets('a change of a collection or of many items that fails says so', (
    tester,
  ) async {
    await full(tester);
    await tap(tester, find.byTooltip(t.more));
    await tap(tester, find.text(t.editCollection));
    await write(tester, field(t.name), 'Beta');
    await tap(tester, find.text(t.save));
    await seeProblem(tester);

    await tester.longPress(find.text('Lamp').last);
    await settle(tester);
    await tap(tester, find.text(t.edit));
    await tap(tester, find.text(t.delete));
    await tap(tester, find.widgetWithText(FilledButton, t.delete));
    await seeProblem(tester);
    expect(find.text(t.selected(n: 1)), findsOneWidget);
  });

  testWidgets('a page that cannot read says so, and has a way back', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: Texts.localizationsDelegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => Live<int>(
                  stream: () => Stream.error(const FormatException('x')),
                  waiting: const Scaffold(),
                  builder: (_, _) => const SizedBox(),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tap(tester, find.text('open'));
    expect(find.text(t.didNotWork), findsOneWidget);
    expect(find.text(t.badFile), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text('open'), findsOneWidget);
  });
}
