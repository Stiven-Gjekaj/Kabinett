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

  testWidgets('a device with no local network shows no code', (tester) async {
    final app = await openServices(tester);
    await showScreen(
      tester,
      app,
      DevicesScreen(localHosts: () async => const []),
    );
    await tester.scrollUntilVisible(find.text(texts.showCode), 200);
    await tester.tap(find.text(texts.showCode));
    await settle(tester);
    expect(find.text(texts.noLocalNetwork), findsOneWidget);
    expect(find.text(texts.showCodeHelp), findsNothing);
    expect(app.sync.isRunning, isFalse);
  });
}
