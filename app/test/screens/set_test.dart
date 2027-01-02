import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  /// Opens a set with the entries A and B. The user owns A.
  Future<Services> open(WidgetTester tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    final entry = newId();
    await app.library.addSet(
      id,
      'Series',
      entries: [
        ChecklistEntry(id: entry, label: 'A'),
        ChecklistEntry(id: newId(), label: 'B'),
      ],
    );
    final rows = await app.db.select(app.db.setEntries).get();
    await app.library.markEntry(rows.firstWhere((row) => row.label == 'A').id);
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.text(t.sets));
    await tap(tester, find.text('Series'));
    return app;
  }

  testWidgets('the mark of an owned entry has its own ground', (tester) async {
    await open(tester);
    final mark = find.byIcon(Icons.check_circle);
    expect(mark, findsOneWidget);
    final ground = tester.widget<DecoratedBox>(
      find.ancestor(of: mark, matching: find.byType(DecoratedBox)).first,
    );
    final colors = Theme.of(tester.element(mark)).colorScheme;
    expect(
      ground.decoration,
      BoxDecoration(color: colors.surface, shape: BoxShape.circle),
    );
  });
}
