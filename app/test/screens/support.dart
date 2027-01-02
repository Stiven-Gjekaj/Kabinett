import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import '../../integration_test/support.dart';

export '../../integration_test/support.dart';

/// The database works outside the clock of a test, so these tests use the real
/// time. They need no device.
void useRealTime() => LiveTestWidgetsFlutterBinding.ensureInitialized();

/// An app with an empty folder. The test removes it at the end.
Future<Services> newApp(WidgetTester tester) async {
  final root = await Directory.systemTemp.createTemp('kabinett-screens');
  final app = await openServices(root);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await app.close();
    await root.delete(recursive: true);
  });
  app.settings
    ..askedForFolder = true
    ..currency = 'EUR'
    ..theme = 'light';
  return app;
}

/// A type with only the parts that a test names.
TypeDef typeWith(
  String name,
  List<FieldDef> fields, {
  List<FieldDef> copyFields = const [],
  List<String> conditions = const [],
  String title = 'name',
}) => TypeDef(
  id: name.toLowerCase(),
  version: 1,
  name: name,
  one: 'item',
  many: 'items',
  title: title,
  thingFields: fields,
  copyFields: copyFields,
  conditions: conditions,
);

const nameField = FieldDef(
  key: 'name',
  label: 'Name',
  kind: FieldKind.text,
  required: true,
);
const makerField = FieldDef(key: 'maker', label: 'Maker', kind: FieldKind.text);

final plainType = typeWith('Plain', const [nameField, makerField]);

Future<void> phone(WidgetTester tester) => _size(tester, const Size(390, 820));

/// The smallest phone that the app supports.
Future<void> smallPhone(WidgetTester tester) =>
    _size(tester, const Size(375, 667));
Future<void> wide(WidgetTester tester) => _size(tester, const Size(1280, 800));

Future<void> _size(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1.5;
  tester.view.physicalSize = size * 1.5;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    tester.view.reset();
    await tester.binding.setSurfaceSize(null);
  });
}

Finder field(String label) => find.widgetWithText(TextField, label);

/// A button in the bar at the bottom.
Finder inBar(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}
