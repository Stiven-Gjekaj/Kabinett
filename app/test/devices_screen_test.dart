import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/screens/devices_screen.dart';

import 'app_support.dart';

void main() {
  testWidgets('a removed device says what happened', (tester) async {
    final app = await openServices(tester);
    await showScreen(tester, app, const DevicesScreen());
    expect(find.text(texts.syncRemoved), findsNothing);
    app.sync.wasRemoved = true;
    await showScreen(tester, app, const DevicesScreen());
    await tester.pump();
    expect(find.text(texts.syncRemoved), findsOneWidget);
  });
}
