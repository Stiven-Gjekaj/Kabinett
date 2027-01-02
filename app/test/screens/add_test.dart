import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/add_screen.dart';
import 'package:kabinett/widgets/navigation.dart';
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
    await phone(tester);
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

  testWidgets('the form does not ask about a value that it does not show', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    final removed = typeWith('Lamps', const [
      nameField,
      FieldDef(
        key: 'shade',
        label: 'Shade',
        kind: FieldKind.text,
        hidden: true,
      ),
    ]);
    final first = await app.library.addCollection(removed, 'Alpha');
    await app.library.addCollection(books, 'Beta');
    await showApp(tester, app);
    unawaited(
      goOver<void>(
        tester.element(inBar(t.add)),
        AddScreen(
          collectionId: first,
          like: const {'name': 'Lamp', 'shade': 'Green', 'unknown': 'Old'},
        ),
      ),
    );
    await settle(tester);

    await selectBeta(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(textIn(tester, 'Book *'), 'Lamp');
  });

  testWidgets('a text that is not a number also counts as a value', (
    tester,
  ) async {
    await form(tester);
    await write(tester, field('Watts'), 'many');
    await selectBeta(tester);
    expect(find.text(t.changeCollection), findsOneWidget);
  });

  testWidgets('Back asks after a change of each part of the copy', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(
      typeWith(
        'Lamps',
        const [nameField],
        copyFields: const [
          FieldDef(key: 'serial', label: 'Serial', kind: FieldKind.text),
        ],
        conditions: const ['Good', 'Bad'],
      ),
      'Alpha',
    );
    await app.library.addLocation('Shelf');
    await showApp(tester, app);

    Future<void> pick(String row, String choice) async {
      await tap(tester, find.text(row));
      await tap(tester, find.widgetWithText(ListTile, choice));
    }

    Future<void> type(String label, String text) async {
      await tester.ensureVisible(field(label));
      await write(tester, field(label), text);
    }

    final changes = <String, Future<void> Function()>{
      'wanted': () => tap(tester, find.text(t.iWantIt)),
      'copies': () => tap(tester, find.byTooltip(t.oneMore)),
      'condition': () => pick(t.condition, 'Good'),
      'location': () => pick(t.location, 'Shelf'),
      'price': () => type(t.pricePaid, '12'),
      'wrong price': () => type(t.pricePaid, 'twelve'),
      'date': () => type(t.acquired, '2020'),
      'copy field': () => type('Serial', '7'),
      'notes': () => type(t.notes, 'From a market'),
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      await tap(tester, inBar(t.add));
      await change();
      await back(tester);
      expect(find.text(t.discardTitle), findsOneWidget, reason: name);
      await tap(tester, find.text(t.discard));
      await settle(tester);
      expect(find.text(t.discardTitle), findsNothing, reason: name);
    }

    // A form without a change closes at once.
    await tap(tester, inBar(t.add));
    await back(tester);
    expect(find.text(t.discardTitle), findsNothing);
  });

  testWidgets('a wrong price does not stop an item that the user wants', (
    tester,
  ) async {
    final (app, _) = await form(tester);
    await write(tester, field('Name *'), 'Lamp');
    await write(tester, field(t.pricePaid), 'about 20');
    await write(tester, field(t.acquired), 'last year');
    await tap(tester, find.text(t.iWantIt));
    await tap(tester, find.text(t.save));
    await settle(tester);
    final thing = await app.db.select(app.db.things).getSingle();
    expect((thing.title, thing.wanted), ('Lamp', true));
  });
}
