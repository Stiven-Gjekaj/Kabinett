import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett_core/kabinett_core.dart' hide Finder;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  useRealTime();
  final t = texts;

  Finder bar(String title) => find.widgetWithText(AppBar, title);

  /// Goes back two times: first to stay, and then to lose the changes.
  Future<void> leave(WidgetTester tester, Finder change, String page) async {
    await back(tester);
    await tap(tester, find.text(t.keepEditing));
    expect(change, findsOneWidget);
    expect(bar(page), findsOneWidget);
    await back(tester);
    await tap(tester, find.text(t.discard));
    await settle(tester);
    expect(find.text(t.discardTitle), findsNothing);
    expect(bar(page), findsNothing);
  }

  testWidgets('the codes of a batch scan go away only after a yes', (
    tester,
  ) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(plainType, 'Alpha');
    await showApp(tester, app);
    await tap(tester, inBar(t.add));

    Future<void> open() async {
      await tap(tester, find.text(t.scanMany));
      expect(find.text(t.scanManyHelp), findsOneWidget);
    }

    await open();
    await back(tester);
    expect(find.text(t.discardTitle), findsNothing);
    expect(bar(t.scanMany), findsNothing);

    await open();
    await write(tester, field(t.typeCode), '12345670');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await leave(tester, find.text('12345670'), t.scanMany);
    expect(await app.db.queryThings(const ThingQuery()).get(), isEmpty);
  });

  testWidgets('a changed type goes away only after a yes', (tester) async {
    await phone(tester);
    final app = await newApp(tester);
    await app.library.addCollection(plainType, 'Alpha');
    await showApp(tester, app);
    await tap(tester, find.text('Alpha'));
    await tap(tester, find.byTooltip(t.more));
    await tap(tester, find.text(t.editType));
    await write(tester, field(t.typeName), 'Changed');
    await leave(tester, find.text('Changed'), t.editType);
    expect((await app.library.type(plainType.id))!.name, 'Plain');
  });
}
