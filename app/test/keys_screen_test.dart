import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/screens/keys_screen.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';

/// A type with a source that takes a key.
TypeDef _type(int number, String source, String guide) => TypeDef.fromJson({
  'formatVersion': 1,
  'id': '11111111-2222-4333-8444-55555555555$number',
  'version': 1,
  'name': 'Type $number',
  'card': {'title': 'name'},
  'thingFields': [
    {'key': 'name', 'label': 'Name', 'kind': 'text'},
  ],
  'copyFields': <Object?>[],
  'lookup': {
    'source': source,
    'site': 'https://api.example.com/',
    'credit': source,
    'hosts': ['api.example.com'],
    'key': {
      'host': 'api.example.com',
      'in': 'header',
      'name': 'X-Key',
      'guide': guide,
    },
    'search': {
      'url': 'https://api.example.com/s?q={query}',
      'id': 'id',
      'name': 'name',
    },
  },
});

void main() {
  testWidgets('the app shows the address of a guide of another person', (
    tester,
  ) async {
    final app = await openServices(tester);
    final other = _type(1, 'Other name', 'https://other.example.org/key');
    await tester.runAsync(() => app.library.installType(other));
    await showScreen(tester, app, const KeysScreen());
    expect(find.text('Other name'), findsOneWidget);
    await tester.tap(find.byTooltip(texts.getKey));
    await settle(tester);
    expect(
      find.textContaining('https://other.example.org/key'),
      findsOneWidget,
    );
    await tester.tap(find.text(texts.cancel));
    await settle(tester);

    // A type of the app names its own source, also for the same host.
    final ours = _type(2, 'Our name', 'https://api.example.com/key');
    app.builtInTypes.add(ours);
    await showScreen(tester, app, const KeysScreen(key: ValueKey('again')));
    expect(find.text('Our name'), findsOneWidget);
    expect(find.text('Other name'), findsNothing);
  });
}
