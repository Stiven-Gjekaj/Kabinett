// Measures the speed targets with 10,000 items, 12,000 copies, and 5,000
// photos. Run it in profile mode on a real device:
//   flutter drive --profile -d macos \
//     --driver=test_driver/integration_test.dart \
//     --target=integration_test/speed_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/data/queries.dart';
import 'package:kabinett/main.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'support.dart';

const _things = int.fromEnvironment('things', defaultValue: 10000);
const _photos = int.fromEnvironment('photos', defaultValue: 5000);

final _pictures = const bool.hasEnvironment('pictures')
    ? Directory(const String.fromEnvironment('pictures'))
    : null;

/// The bytes that make one test photo as large as a photo of a phone.
const _photoBytes = 200 * 1024;

const _words = [
  'Amber', 'Birch', 'Cobalt', 'Delta', 'Ember', 'Falcon', 'Garnet', //
  'Harbor', 'Indigo', 'Juniper', 'Kestrel', 'Lantern', 'Maple', 'Nickel',
];

void _say(String what, Object value) => debugPrint('SPEED $what: $value');

/// Runs [work], and gives its time and the longest stop of the interface.
Future<(int, int)> _watch(Future<void> Function() work) async {
  final clock = Stopwatch()..start();
  var last = 0;
  var longest = 0;
  final timer = Timer.periodic(const Duration(milliseconds: 2), (_) {
    final now = clock.elapsedMilliseconds;
    longest = max(longest, now - last);
    last = now;
  });
  await work();
  longest = max(longest, clock.elapsedMilliseconds - last);
  timer.cancel();
  return (clock.elapsedMilliseconds, longest);
}

Future<void> _fill(Directory root) async {
  final app = await openServices(root);
  final type = app.builtInTypes.firstWhere((type) => type.name == 'Anything');
  await app.library.installType(type);
  final shelf = await app.library.addCollection(type, 'Large shelf');
  final ids = await app.library.addThings(shelf, [
    for (var i = 0; i < _things; i++)
      (
        values: {
          type.title: '${_words[i % 14]} ${_words[(i ~/ 14) % 14]} number$i',
        },
        copies: i % 5 == 0 ? 2 : 1,
        wanted: false,
        copyFields: const {},
      ),
  ]);
  final plain = <(Uint8List, Uint8List)>[];
  for (var i = 0; i < 20; i++) {
    final hash = await app.photos.add(drawnPhoto(i, width: 1200, height: 1600));
    plain.add((
      app.photos.file(hash).readAsBytesSync(),
      app.photos.thumbnail(hash).readAsBytesSync(),
    ));
  }
  final random = Random(1);
  final edits = <Edit>[];
  for (var i = 0; i < _photos; i++) {
    final (full, small) = plain[i % plain.length];
    // Each file is different, and a decoder ignores the bytes at the end.
    final extra = Uint8List(max(16, _photoBytes - full.length));
    for (var j = 0; j + 4 <= extra.length; j += 4) {
      extra.buffer.asByteData().setUint32(j, random.nextInt(1 << 32));
    }
    final bytes = Uint8List.fromList([...full, ...extra]);
    final hash = photoHash(bytes);
    app.photos.file(hash).writeAsBytesSync(bytes);
    app.photos.thumbnail(hash).writeAsBytesSync(small);
    edits.add(
      Edit(RecordKind.photo, newId(), {
        'owner': ids[i],
        'hash': hash,
        'position': 1.0,
      }),
    );
  }
  await app.store.write(edits);
  await app.close();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final t = texts;

  testWidgets('the speed targets', (tester) async {
    // In profile mode, the typing of a test needs its own keyboard.
    tester.testTextInput.register();
    final top = await Directory.systemTemp.createTemp('kabinett-speed');
    addTearDown(() => top.delete(recursive: true));
    final root = Directory(p.join(top.path, 'one'));
    await _fill(root);

    // From the open of the data to a home screen that works.
    final start = Stopwatch()..start();
    final app = await openServices(root);
    _say('open the data, ms', start.elapsedMilliseconds);
    await tester.pumpWidget(
      RepaintBoundary(
        key: screen,
        child: KabinettApp(services: app),
      ),
    );
    while (find.text('Large shelf').hitTestable().evaluate().isEmpty) {
      await tester.pump();
    }
    _say('home screen, ms', start.elapsedMilliseconds);
    final (things, copies, photos) = await app.library.counts();
    _say('items, copies, photos', '$things, $copies, $photos');

    // Search.
    await tap(tester, find.text(t.search).last);
    final field = find.byType(TextField).hitTestable().first;
    final times = <int>[];
    for (final number in [7777, 4321, 9876, 5000, 8888]) {
      final i = number % _things;
      await tester.enterText(field, '');
      await settle(tester, 300);
      final clock = Stopwatch()..start();
      await tester.enterText(field, 'number$i');
      final result = find.textContaining(RegExp('number$i\$'));
      while (result.evaluate().isEmpty) {
        await tester.pump();
        if (clock.elapsed.inSeconds > 10) {
          await picture(tester, _pictures, 'speed-end');
          throw TestFailure('No number$i');
        }
      }
      times.add(clock.elapsedMilliseconds);
    }
    _say('search, ms', times);

    // Scroll the grid.
    await tap(tester, find.text(t.home).last);
    await tap(tester, find.text('Large shelf'));
    await settle(tester, 1500);
    final frames = <FrameTiming>[];
    void take(List<FrameTiming> more) => frames.addAll(more);
    final grid = find.byType(GridView).hitTestable().last;
    binding.addTimingsCallback(take);
    for (var i = 0; i < 8; i++) {
      await tester.fling(grid, const Offset(0, -500), 4000);
      await settle(tester, 900);
    }
    await settle(tester, 1200);
    binding.removeTimingsCallback(take);
    int at(Duration Function(FrameTiming) part, double place) {
      final all = [for (final frame in frames) part(frame).inMicroseconds]
        ..sort();
      return all[((all.length - 1) * place).round()];
    }

    _say('scroll, frames', frames.length);
    for (final (name, part) in [
      ('build', (FrameTiming frame) => frame.buildDuration),
      ('raster', (FrameTiming frame) => frame.rasterDuration),
    ]) {
      _say('scroll $name, us, 50 90 99 100 percent', [
        for (final place in [0.5, 0.9, 0.99, 1.0]) at(part, place),
      ]);
    }
    _say(
      'scroll, frames above 16.7 ms',
      frames
          .where(
            (frame) =>
                frame.buildDuration.inMicroseconds > 16700 ||
                frame.rasterDuration.inMicroseconds > 16700,
          )
          .length,
    );

    // Export and import.
    final file = File(p.join(top.path, 'all.kabinett'));
    _say(
      'export: ms, longest stop',
      await _watch(
        () => exportBundle(
          app.store,
          app.photos,
          file,
          work: app.work,
          onProgress: (_) {},
        ),
      ),
    );
    _say('export, MB', file.lengthSync() ~/ (1024 * 1024));
    await tester.pumpWidget(const SizedBox());
    await app.close();
    final empty = await openServices(Directory(p.join(top.path, 'two')));
    await showApp(tester, empty);
    _say(
      'import: ms, longest stop',
      await _watch(() async {
        final bundle = await OpenedBundle.open(
          file,
          work: empty.work,
          sodium: empty.sodium,
          onProgress: (_) {},
        );
        await bundle.preview(empty.store);
        await bundle.apply(empty.store, empty.photos, onProgress: (_) {});
        await bundle.close();
      }),
    );
    expect(await empty.library.counts(), (things, copies, photos));
    await tester.pumpWidget(const SizedBox());
    await empty.close();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
