import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/widgets/parts.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  /// A small phone with one item in one collection.
  Future<Services> open(
    WidgetTester tester, {
    double scale = 2,
    String name = 'Alpha',
  }) async {
    await smallPhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, name);
    await app.library.addThing(
      id,
      {'name': 'Lamp', 'maker': 'Ada'},
      copyFields: {
        'condition': 'Good',
        'location': await app.library.addLocation('Shelf'),
      },
    );
    await app.library.addSet(
      id,
      'Series',
      entries: [ChecklistEntry(id: newId(), label: 'A')],
    );
    await showApp(tester, app);
    return app;
  }

  /// The text has one line, and it shows each letter.
  void expectWhole(WidgetTester tester, Finder finder) {
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(of: finder, matching: find.byType(RichText)),
    );
    expect(text.didExceedMaxLines, isFalse, reason: '$finder');
    expect(
      text.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(text.size.width + 0.5),
      reason: '$finder',
    );
  }

  testWidgets('a large text does not break the words of an item', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text('Lamp'));
    for (final label in ['Maker', t.condition, t.location]) {
      await tap(tester, find.text(t.copyNumber(n: 1)));
      await tester.ensureVisible(find.text(label, skipOffstage: false));
      expectWhole(tester, find.text(label));
    }
  });

  testWidgets('a large text does not break the filter of a set', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text(t.sets));
    await tap(tester, find.text('Series'));
    for (final label in [t.all, t.owned, t.missing]) {
      expectWhole(tester, find.text(label));
    }
    await tap(tester, find.text(t.missing));
    expect(find.text(t.nothingFound), findsNothing);
  });

  testWidgets('a large text shows the titles in the bar', (tester) async {
    final app = await open(tester, name: 'Blue cups');
    await tap(tester, find.text('Blue cups'));
    final title = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(BarTitle),
        matching: find.byType(RichText),
      ),
    );
    expect(title.didExceedMaxLines, isFalse);

    final thing = await app.db.select(app.db.things).getSingle();
    await app.store.write([Edit.delete(RecordKind.thing, thing.id)]);
    await settle(tester);
    // The help of the empty page can move away from the round button.
    await tester.drag(find.byType(Empty), const Offset(0, -600));
    await settle(tester);
    final add = tester.getRect(find.byType(FloatingActionButton));
    final last = tester.getRect(find.text(t.importCsv));
    expect(add.overlaps(last), isFalse);

    await tap(tester, inBar(t.more));
    await tap(tester, find.text(t.settings));
    await tap(tester, find.text(t.trash));
    expectWhole(
      tester,
      find.descendant(of: find.byType(AppBar), matching: find.text(t.trash)),
    );
    expect(find.byTooltip(t.emptyTrash), findsOneWidget);
  });

  testWidgets('the usual text keeps the label next to the value', (
    tester,
  ) async {
    await open(tester, scale: 1);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text('Lamp'));
    expect(
      tester.getTopLeft(find.text('Maker')).dy,
      tester.getTopLeft(find.text('Ada')).dy,
    );
  });
}
