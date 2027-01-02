import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  final lamps = typeWith('Lamps', const [
    nameField,
    makerField,
    FieldDef(key: 'watts', label: 'Watts', kind: FieldKind.number),
  ]);
  final books = typeWith('Books', const [
    FieldDef(key: 'book', label: 'Book', kind: FieldKind.text, required: true),
    makerField,
  ], title: 'book');

  Future<(Services, String)> form(WidgetTester tester) async {
    phone(tester);
    final app = await newApp(tester);
    final first = await app.library.addCollection(lamps, 'Alpha');
    final second = await app.library.addCollection(books, 'Beta');
    app.settings.lastCollection = first;
    await showApp(tester, app);
    await tap(tester, inBar(t.add));
    return (app, second);
  }

  Future<void> selectBeta(WidgetTester tester) async {
    await tap(tester, find.widgetWithText(ActionChip, 'Alpha'));
    await tap(tester, find.widgetWithText(ListTile, 'Beta'));
  }

  String textIn(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  testWidgets('a different collection keeps what the user typed', (
    tester,
  ) async {
    final (app, beta) = await form(tester);
    await write(tester, field('Name *'), 'Lamp');
    await write(tester, field('Maker'), 'Ada');
    await tap(tester, field(t.pricePaid));
    await write(tester, field(t.pricePaid), '12');
    await write(tester, field(t.notes), 'From a market');

    await selectBeta(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(textIn(tester, 'Book *'), 'Lamp');
    expect(textIn(tester, 'Maker'), 'Ada');
    await tap(tester, find.text(t.save));
    await settle(tester);

    final thing = await app.db.select(app.db.things).getSingle();
    final copy = await app.db.select(app.db.copies).getSingle();
    expect((thing.collectionId, thing.title), (beta, 'Lamp'));
    expect((copy.paidMinor, copy.notes), (1200, 'From a market'));
  });

  testWidgets('the form asks before a value without a place goes away', (
    tester,
  ) async {
    await form(tester);
    await write(tester, field('Name *'), 'Lamp');
    await write(tester, field('Watts'), '40');

    await selectBeta(tester);
    expect(find.textContaining('Watts: 40'), findsOneWidget);
    await tap(tester, find.text(t.cancel));
    expect(textIn(tester, 'Name *'), 'Lamp');
    expect(textIn(tester, 'Watts'), '40');

    await selectBeta(tester);
    await tap(tester, find.text(t.changeCollection));
    expect(textIn(tester, 'Book *'), 'Lamp');
    expect(field('Watts'), findsNothing);
  });

  testWidgets('a text that is not a number also counts as a value', (
    tester,
  ) async {
    await form(tester);
    await write(tester, field('Watts'), 'many');
    await selectBeta(tester);
    expect(find.text(t.changeCollection), findsOneWidget);
  });
}
