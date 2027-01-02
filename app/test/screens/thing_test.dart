import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/queries.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/widgets/ask.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  final lamps = typeWith(
    'Lamps',
    const [
      nameField,
      makerField,
      FieldDef(key: 'about', label: 'About', kind: FieldKind.longText),
    ],
    copyFields: const [
      FieldDef(
        key: 'serial',
        label: 'Serial',
        kind: FieldKind.text,
        required: true,
      ),
    ],
  );

  /// Opens an item with one copy.
  Future<(Services, String)> open(
    WidgetTester tester, {
    bool wanted = false,
  }) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(lamps, 'Alpha');
    final thing = await app.library.addThing(
      id,
      {'name': 'Lamp', 'maker': 'Ada'},
      copies: wanted ? 0 : 1,
      wanted: wanted,
      copyFields: wanted ? const {} : const {'v:serial': 'A7', 'notes': 'Old'},
    );
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text('Lamp'));
    return (app, thing);
  }

  testWidgets('a necessary field of an item cannot become empty', (
    tester,
  ) async {
    await open(tester);
    final save = find.widgetWithText(FilledButton, t.save);
    bool canSave() => tester.widget<FilledButton>(save).onPressed != null;
    Future<void> empty(String shown, String label) async {
      await tap(tester, find.text(shown));
      await write(tester, field(label), '');
    }

    await empty('Ada', 'Maker');
    expect(canSave(), isTrue);
    await tap(tester, find.text(t.cancel));
    await empty('Lamp', 'Name *');
    expect(canSave(), isFalse);
    await tap(tester, find.text(t.cancel));
    await empty('A7', 'Serial *');
    expect(canSave(), isFalse);
    await tap(tester, find.text(t.cancel));
  });

  testWidgets('a double tap adds one copy, and Undo removes it', (
    tester,
  ) async {
    final (app, thing) = await open(tester, wanted: true);
    await waitFor(tester, find.text(t.addCopy));
    await tester.tap(find.text(t.addCopy));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text(t.addCopy), warnIfMissed: false);
    await settle(tester);
    expect(await app.library.copiesOf(thing), hasLength(1));
    expect((await app.library.thing(thing))!.wanted, isFalse);

    await tap(tester, find.text(t.undo));
    await settle(tester);
    expect(await app.library.copiesOf(thing), isEmpty);
    expect((await app.library.thing(thing))!.wanted, isTrue);
  });

  testWidgets('a deleted copy and a deleted photo come back with Undo', (
    tester,
  ) async {
    final (app, thing) = await open(tester);
    await tap(tester, find.byTooltip(t.copyMenu(n: 1)));
    await tap(tester, find.text(t.deleteCopy));
    expect(find.text(t.copyInTrash), findsOneWidget);
    expect(await app.library.copiesOf(thing), isEmpty);
    await tap(tester, find.text(t.undo));
    await settle(tester);
    expect((await app.library.copiesOf(thing)).single.notes, 'Old');

    final hash = await app.photos.add(drawnPhoto(1));
    await app.library.addPhoto(thing, RecordKind.thing, hash);
    Future<int> photos() async =>
        (await app.library.watchThing(thing).first)!.photos.length;
    await tap(tester, find.byTooltip(t.photoMenu));
    await tap(tester, find.text(t.deletePhoto));
    expect(find.text(t.photoInTrash), findsOneWidget);
    expect(await photos(), 0);
    await tap(tester, find.text(t.undo));
    await settle(tester);
    expect(await photos(), 1);
  });

  testWidgets('a tap beside a dialog asks before the text goes away', (
    tester,
  ) async {
    final (app, _) = await open(tester);
    Future<void> beside() async {
      await tester.tapAt(const Offset(8, 8));
      await settle(tester);
    }

    /// Changes one dialog, and answers the question with both answers.
    Future<void> check(Finder open, Finder text, String typed) async {
      await tap(tester, open);
      await write(tester, text, typed);
      await beside();
      expect(find.text(t.discardTitle), findsOneWidget, reason: typed);
      await tap(tester, find.text(t.keepEditing));
      expect(
        tester.widget<TextField>(text).controller!.text,
        typed,
        reason: typed,
      );
      await beside();
      await tap(tester, find.text(t.discard));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing, reason: typed);
    }

    await check(find.text('Ada'), field('Maker'), 'Bo');
    await app.library.editCopy(
      (await app.db.select(app.db.copies).getSingle()).id,
      {'paid': const Money(700, 'EUR').toJson()},
    );
    await check(find.text('7.00 EUR'), field(t.amount), '12');
    await check(find.text(t.recordValue), field(t.valueSource), 'A shop');
    final inDialog = find.descendant(
      of: find.byType(AlertDialog).first,
      matching: find.byType(TextField),
    );
    await check(find.text('Old'), inDialog, 'A long note');

    // No question without a change, and no question after Cancel.
    await tap(tester, find.text('Old'));
    await beside();
    expect(find.byType(AlertDialog), findsNothing);
    await tap(tester, find.text('Old'));
    await write(tester, inDialog, 'New');
    await tap(tester, find.text(t.cancel));
    expect(find.byType(AlertDialog), findsNothing);
    expect((await app.db.select(app.db.copies).getSingle()).notes, 'Old');
  });

  testWidgets('a copy shows its facts, and the empty ones wait in a menu', (
    tester,
  ) async {
    final (app, thing) = await open(tester);
    await waitFor(tester, find.text('A7'));
    expect(find.text(t.notSet), findsNothing);
    expect(find.text(t.condition), findsNothing);

    await tap(tester, find.text(t.addDetail).last);
    expect(find.widgetWithText(ListTile, t.notes), findsNothing);
    await tap(tester, find.widgetWithText(ListTile, t.condition));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Good',
    );
    await settle(tester);
    await tap(tester, find.text(t.save));
    await settle(tester);
    expect(find.text(t.condition), findsOneWidget);
    expect((await app.library.copiesOf(thing)).single.condition, 'Good');
  });

  testWidgets('a copy shows the last value of a day', (tester) async {
    final (app, thing) = await open(tester);
    final copy = (await app.library.copiesOf(thing)).single.id;
    // The ids are random, so a few values can be correct by chance.
    for (var i = 1; i <= 12; i++) {
      await app.library.addValue(copy, Money(i, 'EUR'), date: '2026-01-01');
    }
    final shown = (await app.library.details(thing))!.copies.single.history;
    expect(
      [for (final value in shown) value.minor],
      [for (var i = 1; i <= 12; i++) i],
    );
    await waitFor(tester, find.textContaining('0.12 EUR'));
  });

  testWidgets('a note has a limit, and an old long note stays whole', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    await showApp(tester, app);
    final context = tester.element(find.byType(NavigationBar));

    Future<String?> type(String initial, String text) async {
      final answer = askText(context, title: 'Note', initial: initial);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, text);
      await tap(tester, find.text(texts.save));
      return answer;
    }

    expect(await type('', 'a' * (maxLongText + 5)), hasLength(maxLongText));
    final old = 'b' * (maxLongText + 50);
    expect(await type(old, old.substring(1)), old.substring(1));
  });
}
