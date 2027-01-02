import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  testWidgets('a copy says that its collection comes back too', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final alpha = await app.library.addCollection(plainType, 'Alpha');
    final lamp = await app.library.addThing(alpha, {'name': 'Lamp'});
    final copy = (await app.library.copiesOf(lamp)).single.id;
    await app.store.write([Edit.delete(RecordKind.copy, copy)]);
    await app.store.write([Edit.delete(RecordKind.collection, alpha)]);
    await showApp(tester, app);
    await tap(tester, inBar(t.more));
    await tap(tester, find.text(t.settings));
    await tap(tester, find.text(t.trash));
    final also = find.textContaining(t.restoresAlso(names: 'Alpha'));
    expect(
      find.ancestor(of: also, matching: find.byType(ListTile)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.ancestor(of: also, matching: find.byType(ListTile)),
        matching: find.text('Lamp'),
      ),
      findsOneWidget,
    );
  });
}
