// Shows each main screen with data, and saves a picture of it.
//
// flutter test integration_test/tour_test.dart -d macos \
//   --dart-define=pictures=/a/folder

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Finder;
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/data/queries.dart';
import 'package:kabinett/data/services.dart';
import 'package:kabinett/screens/add_screen.dart';
import 'package:kabinett/screens/backup_screen.dart';
import 'package:kabinett/screens/collection_screen.dart';
import 'package:kabinett/screens/devices_screen.dart';
import 'package:kabinett/screens/export_screen.dart';
import 'package:kabinett/screens/find_screen.dart';
import 'package:kabinett/screens/gallery_screen.dart';
import 'package:kabinett/screens/history_screen.dart';
import 'package:kabinett/screens/home_screen.dart';
import 'package:kabinett/screens/keys_screen.dart';
import 'package:kabinett/screens/loans_screen.dart';
import 'package:kabinett/screens/locations_screen.dart';
import 'package:kabinett/screens/new_collection_screen.dart';
import 'package:kabinett/screens/set_screen.dart';
import 'package:kabinett/screens/settings_screen.dart';
import 'package:kabinett/screens/statistics_screen.dart';
import 'package:kabinett/screens/thing_screen.dart';
import 'package:kabinett/screens/trash_screen.dart';
import 'package:kabinett/screens/type_editor_screen.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _pictures = String.fromEnvironment('pictures');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each screen opens with data and without a fault', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final root = await Directory.systemTemp.createTemp('kabinett-tour');
    addTearDown(() => root.delete(recursive: true));
    final app = await openServices(root);
    addTearDown(app.close);
    final to = _pictures.isEmpty ? null : Directory(_pictures);
    addTearDown(tester.view.reset);

    // A phone keeps its own size, because its keyboard is real.
    final isPhone = Platform.isAndroid || Platform.isIOS;
    void size(double width, double height) {
      if (isPhone) return;
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = Size(width, height) * 1.5;
    }

    size(400, 820);
    app.settings.theme = 'light';
    await showApp(tester, app);
    await picture(tester, to, 'phone-light-welcome');

    final made = await _fill(app);

    final details = (await app.library.watchThing(made.thing).first)!;

    final screens = <String, Widget Function()>{
      'home': HomeScreen.new,
      'new-collection': () => NewCollectionScreen(onMade: (_) {}),
      'collection': () => CollectionScreen(id: made.cards),
      'collection-coins': () => CollectionScreen(id: made.coins),
      'thing': () => ThingScreen(id: made.thing),
      'thing-coin': () => ThingScreen(id: made.coin),
      'add': () => AddScreen(collectionId: made.cards),
      'find': () => const FindScreen(),
      'set': () => SetScreen(id: made.set, type: made.type),
      'statistics': () => const StatisticsScreen(),
      'loans': () => const LoansScreen(),
      'locations': () => const LocationsScreen(),
      'settings': () => const SettingsScreen(),
      'ai': () => const AiScreen(),
      'keys': () => const KeysScreen(),
      'devices': () => const DevicesScreen(),
      'backup': () => const BackupScreen(),
      'trash': () => const TrashScreen(),
      'history': () => HistoryScreen(thing: details),
      'gallery': () => const GalleryScreen(kind: GalleryKind.type),
      'type-editor': () => TypeEditorScreen(type: made.type),
      'export': () => const ExportAllScreen(),
    };

    final faults = <String>{};
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final (layout, width, height) in [
      ('phone', 400.0, 820.0),
      ('large-text', 400.0, 820.0),
      if (!isPhone) ('desktop', 1280.0, 800.0),
    ]) {
      size(width, height);
      tester.platformDispatcher.textScaleFactorTestValue =
          layout == 'large-text' ? 2 : 1;
      for (final theme in const ['light', 'dark']) {
        app.settings.theme = theme;
        await showApp(tester, app);
        for (final MapEntry(:key, :value) in screens.entries) {
          final navigator = tester
              .stateList<NavigatorState>(find.byType(Navigator))
              .last;
          navigator.push<void>(MaterialPageRoute(builder: (_) => value()));
          await settle(tester, 900);
          final fault = tester.takeException();
          if (fault != null) {
            faults.add('$layout $key: ${'$fault'.split('\n').first}');
          }
          for (final (name, rule) in [
            ('label', labeledTapTargetGuideline),
            if (isPhone) ('size', androidTapTargetGuideline),
          ]) {
            final result = await rule.evaluate(tester);
            if (!result.passed) {
              faults.add('$layout $theme $key $name: ${result.reason}');
            }
          }
          await picture(tester, to, '$layout-$theme-$key');
          navigator.pop();
          await settle(tester, 400);
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
    expect(faults, isEmpty, reason: faults.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));
}

typedef _Made = ({
  String cards,
  String coins,
  String thing,
  String coin,
  String set,
  TypeDef type,
});

/// Makes two collections. All names are invented.
Future<_Made> _fill(Services app) async {
  final library = app.library;
  Future<TypeDef> type(String file) async =>
      TypeDef.parse(await rootBundle.loadString('assets/types/$file.json'));
  final cardType = await type('pokemon');
  final coinType = await type('coins');
  final cards = await library.addCollection(
    cardType,
    'My cards',
    color: 0xFFB74834,
  );
  final coins = await library.addCollection(coinType, 'Coins of Europe');
  final room = await library.addLocation('Study');
  final box = await library.addLocation('Blue box', parent: room);
  const names = [
    'River Fox', 'Stone Heron', 'Ember Moth', 'Old Lantern', 'Glass Beetle', //
    'Night Ferry', 'Copper Wren', 'Salt Giant', 'Paper Crane', 'Winter Hare',
    'Clay Drummer',
    'Tall Grass Spirit',
    'The Very Long Name of a Quiet Harbour Guardian',
    'Moss Turtle',
  ];
  final ids = <String>[];
  for (final (i, name) in names.indexed) {
    final id = await library.addThing(
      cards,
      {
        'name': name,
        'set_name': i.isEven ? 'First Harbour' : 'Northern Lights',
        'number': '${i + 1}/120',
      },
      copies: i == 5 ? 0 : 1 + i % 3 ~/ 2,
      wanted: i == 5,
      copyFields: {
        'paid': Money(350 + i * 125, 'EUR').toJson(),
        'acquired': '2025-0${1 + i % 9}-12',
        'location': box,
      },
    );
    ids.add(id);
    if (i % 4 != 3) {
      final hash = await app.photos.add(drawnPhoto(i));
      await library.addPhoto(id, RecordKind.thing, hash);
    }
  }
  final coin = await library.addThing(
    coins,
    {'name': '2 euro, Republic', 'country': 'Italy', 'year': 2002},
    copyFields: {
      'paid': const Money(200, 'EUR').toJson(),
      'condition': coinType.conditions.first,
    },
  );
  await library.addPhoto(
    coin,
    RecordKind.thing,
    await app.photos.add(drawnPhoto(2, height: 600)),
  );
  final copies = await library.copiesOf(ids.first);
  await library.addValue(
    copies.first.id,
    const Money(900, 'EUR'),
    date: '2026-02-01',
  );
  await library.addValue(
    copies.first.id,
    const Money(1250, 'EUR'),
    date: '2026-09-01',
  );
  final lent = await library.copiesOf(ids[1]);
  await library.lend(
    lent.first.id,
    borrower: 'Robin',
    date: '2026-11-02',
    due: '2026-12-01',
  );
  final set = await library.addSet(
    cards,
    'First Harbour',
    entries: [
      for (final (i, name) in names.indexed)
        ChecklistEntry(id: 'e$i', label: name, number: '${i + 1}'),
    ],
  );
  await library.linkThings(cards, ids);
  final gone = await library.addThing(cards, {'name': 'Broken Kite'});
  await app.store.write([Edit.delete(RecordKind.thing, gone)]);
  await app.backUp(BackupReason.manual);
  return (
    cards: cards,
    coins: coins,
    thing: ids.first,
    coin: coin,
    set: set,
    type: cardType,
  );
}
