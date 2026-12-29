import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kabinett/data/services.dart';
import 'package:kabinett/l10n/texts.dart';
import 'package:kabinett/main.dart';
import 'package:kabinett/platform/secrets.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:kabinett_core/kabinett_core.dart' as core show Finder;
import 'package:material_ui/material_ui.dart';

/// A transport that never uses the network.
class NoNetwork implements LookupTransport {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw const LookupException(LookupProblem.offline);
}

/// Finds nothing, so that a test does not show itself on the network.
class NoFinder implements core.Finder {
  @override
  Stream<List<NearDevice>> get near => const Stream.empty();
  @override
  Future<void> start(String name, int port) async {}
  @override
  Future<void> stop() async {}
}

Future<Services> openServices(Directory root) => Services.open(
  root: root,
  secrets: MemorySecrets(),
  transport: NoNetwork(),
  finder: NoFinder(),
);

final screen = GlobalKey();

Future<void> showApp(WidgetTester tester, Services app) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: screen,
      child: KabinettApp(key: UniqueKey(), services: app),
    ),
  );
  await settle(tester);
}

/// Waits for the database and the animations.
Future<void> settle(WidgetTester tester, [int milliseconds = 700]) async {
  final end = DateTime.now().add(Duration(milliseconds: milliseconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// A plain picture with one shape. No real item is on it.
Uint8List drawnPhoto(int seed, {int width = 600, int height = 840}) {
  final colors = [
    img.ColorRgb8(183, 72, 52),
    img.ColorRgb8(44, 98, 120),
    img.ColorRgb8(196, 150, 60),
    img.ColorRgb8(74, 110, 76),
    img.ColorRgb8(110, 80, 124),
  ];
  final back = colors[seed % colors.length];
  final front = colors[(seed * 3 + 1) % colors.length];
  final picture = img.Image(width: width, height: height);
  img.fill(picture, color: back);
  img.fillCircle(
    picture,
    x: width ~/ 2,
    y: height ~/ 2,
    radius: width ~/ (3 + seed % 3),
    color: front == back ? img.ColorRgb8(240, 236, 226) : front,
  );
  return img.encodeJpg(picture, quality: 85);
}

/// Saves the pixels of the app. It gives no picture without a folder.
Future<void> picture(WidgetTester tester, Directory? to, String name) async {
  final shown = screen.currentContext;
  if (to == null || shown == null) return;
  final boundary = shown.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(
    pixelRatio: tester.view.devicePixelRatio,
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  await to.create(recursive: true);
  await File('${to.path}/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
}

/// The texts that the test looks for.
final texts = lookupTexts(const Locale('en'));

/// Taps an element after it is on the screen.
Future<void> tap(WidgetTester tester, Finder finder) async {
  await settle(tester, 100);
  // A list makes only the entries that are near the screen.
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    final lists = find.byType(ListView).hitTestable();
    if (lists.evaluate().isNotEmpty) {
      await tester.drag(lists.last, const Offset(0, -300), warnIfMissed: false);
    }
    await settle(tester, 300);
  }
  await waitFor(tester, finder);
  // The focus of a text field can scroll the page back one time.
  for (var i = 0; i < 5 && finder.hitTestable().evaluate().isEmpty; i++) {
    await tester.ensureVisible(finder.first);
    await settle(tester, 300);
  }
  await tester.tap(finder.hitTestable().first);
  await settle(tester, 400);
}

/// Types a text, and waits until the buttons that need it are active.
Future<void> write(WidgetTester tester, Finder field, String text) async {
  await waitFor(tester, field);
  await tester.enterText(field, text);
  await settle(tester, 200);
}

Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration limit = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(limit);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      throw TestFailure('The screen does not show $finder');
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
}
