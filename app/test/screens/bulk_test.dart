import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/queries.dart';
import 'package:kabinett/data/services.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Future<(Services, List<String>)> open(WidgetTester tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    final things = [
      await app.library.addThing(
        id,
        {'name': 'Lamp', 'maker': 'Ada'},
        copyFields: {'condition': 'Good'},
      ),
      await app.library.addThing(id, {'name': 'Pen', 'maker': 'Bo'}),
      await app.library.addThing(id, {'name': 'Cup'}),
    ];
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    return (app, things);
  }

  Future<void> edit(WidgetTester tester, String action) async {
    await waitFor(tester, find.text('Lamp'));
    await tester.longPress(find.text('Lamp').last);
    await settle(tester);
    await tap(tester, find.byTooltip(t.selectAll));
    await tap(tester, find.text(t.edit));
    await tap(tester, find.text(action));
  }

  Future<List<Object?>> makers(Services app, List<String> things) async => [
    for (final id in things)
      (await app.library.watchThing(id).first)!.values['maker'],
  ];

  Future<List<String?>> conditions(Services app, List<String> things) async => [
    for (final id in things) (await app.library.copiesOf(id)).single.condition,
  ];

  testWidgets('an empty value asks first, and Undo gives the values back', (
    tester,
  ) async {
    final (app, things) = await open(tester);
    await edit(tester, t.changeField);
    await tap(tester, find.widgetWithText(ListTile, 'Maker'));
    await tap(tester, find.text(t.save));
    expect(find.text(t.emptyMany(field: 'Maker', n: 3)), findsOneWidget);
    await tap(tester, find.text(t.cancel));
    expect(await makers(app, things), ['Ada', 'Bo', null]);

    // The selection stays after the answer No.
    await tap(tester, find.text(t.edit));
    await tap(tester, find.text(t.changeField));
    await tap(tester, find.widgetWithText(ListTile, 'Maker'));
    await tap(tester, find.text(t.save));
    await tap(tester, find.text(t.makeEmpty));
    expect(await makers(app, things), [null, null, null]);
    await tap(tester, find.text(t.undo));
    await settle(tester);
    expect(await makers(app, things), ['Ada', 'Bo', null]);
  });

  testWidgets('a field that an item needs cannot become empty', (tester) async {
    final (app, things) = await open(tester);
    await edit(tester, t.changeField);
    await tap(tester, find.widgetWithText(ListTile, 'Name'));
    final save = find.widgetWithText(FilledButton, t.save);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await write(tester, field('Name *'), 'Same');
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tap(tester, save);
    final details = await app.library.watchThing(things.first).first;
    expect(details!.row.title, 'Same');
  });

  testWidgets('the condition of many copies has a way back', (tester) async {
    final (app, things) = await open(tester);
    await edit(tester, t.setCondition);
    await tap(tester, find.text(t.save));
    expect(find.text(t.emptyMany(field: t.condition, n: 3)), findsOneWidget);
    await tap(tester, find.text(t.makeEmpty));
    expect(await conditions(app, things), [null, null, null]);
    await tap(tester, find.text(t.undo));
    await settle(tester);
    expect(await conditions(app, things), ['Good', null, null]);
  });
}
