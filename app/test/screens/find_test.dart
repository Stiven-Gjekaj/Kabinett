import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/find_screen.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Future<(Services, String)> search(WidgetTester tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(
      typeWith('Lamps', const [
        nameField,
        FieldDef(key: 'barcode', label: 'Barcode', kind: FieldKind.text),
      ]),
      'Alpha',
    );
    await showApp(tester, app);
    await tap(tester, inBar(t.search));
    return (app, id);
  }

  final box = find.descendant(
    of: find.byType(FindScreen),
    matching: find.byType(TextField),
  );

  testWidgets('the answer for a code changes when the item is added', (
    tester,
  ) async {
    final (app, id) = await search(tester);
    await write(tester, box, '4006381333931');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(find.text(t.noNotOwned), findsOneWidget);

    final thing = await app.library.addThing(id, {
      'name': 'Lamp',
      'barcode': '4006381333931',
    });
    await settle(tester);
    expect(find.text(t.yesOne(n: 1)), findsOneWidget);
    await app.store.write([Edit.delete(RecordKind.thing, thing)]);
    await settle(tester);
    expect(find.text(t.noNotOwned), findsOneWidget);
  });

  testWidgets('Add after No starts with the words of the search', (
    tester,
  ) async {
    final (app, id) = await search(tester);
    await write(tester, box, 'Blue teapot');
    await settle(tester);
    await tap(tester, find.text(t.addItem));
    expect(
      tester.widget<TextField>(field('Name *')).controller!.text,
      'Blue teapot',
    );
    await back(tester);
    expect(find.text(t.discardTitle), findsNothing);

    // After Yes the words are the ones of a different item.
    await app.library.addThing(id, {'name': 'Blue teapot'});
    await settle(tester);
    await tap(tester, find.text(t.addItem));
    expect(tester.widget<TextField>(field('Name *')).controller!.text, isEmpty);
  });

  testWidgets('a code that the user typed goes to the field for the code', (
    tester,
  ) async {
    await search(tester);
    await write(tester, box, '4006381333931');
    await settle(tester);
    await tap(tester, find.text(t.addItem));
    String textIn(String label) =>
        tester.widget<TextField>(field(label)).controller!.text;
    expect((textIn('Name *'), textIn('Barcode')), ('', '4006381333931'));
  });
}
