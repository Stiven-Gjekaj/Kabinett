import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/l10n/texts.dart';
import 'package:kabinett/screens/statistics_screen.dart';
import 'package:kabinett/theme.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  testWidgets('the value says how many copies it is for', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    final id = await app.library.addCollection(plainType, 'Alpha');
    final thing = await app.library.addThing(
      id,
      {'name': 'Lamp'},
      copies: 2,
      copyFields: {'paid': const Money(2000, 'EUR').toJson()},
    );
    final [first, second] = await app.library.copiesOf(thing);
    await app.library.addValue(
      first.id,
      const Money(500, 'EUR'),
      date: '2020-01-01',
    );
    await tester.pumpWidget(
      Scope(
        services: app,
        child: MaterialApp(
          theme: kabinettTheme(Brightness.light),
          localizationsDelegates: Texts.localizationsDelegates,
          home: const StatisticsScreen(),
        ),
      ),
    );
    await settle(tester);
    expect(find.text(t.valueNowOf(n: 1, total: 2)), findsOneWidget);
    expect(find.text(t.valueNow), findsNothing);

    await app.library.addValue(
      second.id,
      const Money(500, 'EUR'),
      date: '2020-01-01',
    );
    await settle(tester);
    expect(find.text(t.valueNow), findsOneWidget);
  });
}
