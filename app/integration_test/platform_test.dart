// Tests the parts that each platform does in its own way.
//
// flutter test integration_test/platform_test.dart -d macos

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/platform/text_reader.dart';
import 'package:kabinett/screens/add_screen.dart';
import 'package:kabinett/screens/find_screen.dart';
import 'package:kabinett/screens/home_screen.dart';
import 'package:kabinett/screens/settings_screen.dart';
import 'package:kabinett_core/kabinett_core.dart' show foldText;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Draws black lines of text on a light card.
Future<Uint8List> _written(List<String> lines) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFFF4EFE2), BlendMode.src);
  for (final (i, line) in lines.indexed) {
    TextPainter(
        text: TextSpan(
          text: line,
          style: const TextStyle(color: Color(0xFF111111), fontSize: 48),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, Offset(60, 80 + i * 120));
  }
  final image = await recorder.endRecording().toImage(900, 600);
  final pixels = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  return img.encodeJpg(
    img.Image.fromBytes(
      width: 900,
      height: 600,
      bytes: pixels!.buffer,
      numChannels: 4,
    ),
    quality: 90,
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('it reads the text of a photo on the device', (tester) async {
    final photo = await _written(['River Fox', 'Number 25/120', 'ISBN 97801']);
    final lines = await TextReader.read(photo);
    debugPrint('Text: $lines');
    final all = foldText(lines.join(' ')).replaceAll(' ', '');
    for (final part in ['riverfox', '25/120', '97801']) {
      expect(all, contains(part));
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a photo without text gives nothing', (tester) async {
    expect(await TextReader.read(drawnPhoto(1)), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets(
    'the keyboard opens each main place',
    (tester) async {
      final root = await Directory.systemTemp.createTemp('kabinett-keys');
      addTearDown(() => root.delete(recursive: true));
      final app = await openServices(root);
      addTearDown(app.close);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      await app.library.addCollection(app.builtInTypes.first, 'Shelf');
      await showApp(tester, app);

      Future<void> press(LogicalKeyboardKey key) async {
        final held = Platform.isMacOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await tester.sendKeyDownEvent(held);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(held);
        await settle(tester);
      }

      await press(LogicalKeyboardKey.keyK);
      expect(find.byType(FindScreen), findsOneWidget);
      await press(LogicalKeyboardKey.comma);
      expect(find.byType(SettingsScreen), findsOneWidget);
      await press(LogicalKeyboardKey.digit1);
      expect(find.byType(HomeScreen), findsOneWidget);
      await press(LogicalKeyboardKey.keyN);
      expect(find.byType(AddScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
    skip: Platform.isAndroid || Platform.isIOS,
  );
}
