import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zxing/scanner.dart' as zxing;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  testWidgets('the scan of many codes goes on after each code', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(plainType, 'Alpha');
    await showApp(tester, app);
    await tap(tester, inBar(t.add));
    await tap(tester, find.text(t.scanMany));
    await settle(tester);

    // The scanner gives its controller only to the layer above the camera.
    final layer = find.byWidgetPredicate(
      (widget) => '${widget.runtimeType}' == 'TemplateOverlay',
    );
    final controller =
        (tester.widget(layer) as dynamic).layout.controller
            as zxing.ScannerController;
    for (final code in ['12345670', '96385074']) {
      const style = zxing.BarcodeStyle();
      final symbol = await style.encode(code);
      await controller.readImage(await style.toPng(symbol, size: 600));
      await settle(tester, 1500);
      expect(find.text('Scan again'), findsNothing);
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text(code)),
        findsOneWidget,
      );
      expect(controller.value.status, isNot(zxing.ScannerStatus.paused));
    }
  });

  testWidgets('a page with a scanner has one button to close it', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(plainType, 'Alpha');
    await showApp(tester, app);
    await tap(tester, inBar(t.add));
    for (final name in [t.scan, t.scanMany]) {
      await tap(tester, find.text(name));
      await settle(tester, 1000);
      expect(find.byType(zxing.BarcodeScanner), findsOneWidget);
      expect(find.byType(zxing.ScannerCloseButton), findsNothing);
      await back(tester);
    }
  });
}
