import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide Finder;
import 'package:kabinett/data/services.dart';
import 'package:kabinett/l10n/texts.dart';
import 'package:kabinett/platform/secrets.dart';
import 'package:kabinett/widgets/scope.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

/// Gives made answers and keeps each request. It never uses the network.
class Answers implements LookupTransport {
  Answers([this.give]);
  final LookupResponse Function(LookupRequest request)? give;
  final asked = <Uri>[];

  @override
  Future<LookupResponse> send(LookupRequest request, {int maxBytes = 0}) async {
    asked.add(request.uri);
    return give?.call(request) ??
        (throw const LookupException(LookupProblem.offline));
  }
}

/// Finds nothing, so that a test does not show itself on the network.
class NoFinder implements Finder {
  @override
  Stream<List<NearDevice>> get near => const Stream.empty();
  @override
  Future<void> start(String name, int port) async {}
  @override
  Future<void> stop() async {}
}

final texts = lookupTexts(const Locale('en'));

/// Opens the services in a new temporary folder.
Future<Services> openServices(
  WidgetTester tester, {
  LookupTransport? transport,
}) async => (await tester.runAsync(() async {
  final folder = await Directory.systemTemp.createTemp('kabinett-app');
  final app = await Services.open(
    root: folder,
    secrets: MemorySecrets(),
    transport: transport ?? Answers(),
    finder: NoFinder(),
  );
  addTearDown(
    () => tester.runAsync(() async {
      // The full close waits for the settings, and they belong to the clock of
      // the test. That clock does not move here.
      await app.sync.close();
      await app.store.close();
      await folder.delete(recursive: true);
    }),
  );
  return app;
}))!;

Future<void> showScreen(WidgetTester tester, Services app, Widget home) async {
  await tester.pumpWidget(
    Scope(
      services: app,
      child: MaterialApp(
        localizationsDelegates: Texts.localizationsDelegates,
        supportedLocales: Texts.supportedLocales,
        home: home,
      ),
    ),
  );
  await settle(tester);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    // The settings save themselves, and only the clock of the test ends that.
    await settle(tester);
  });
}

/// Gives the database and the files time, and then draws the screen.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
