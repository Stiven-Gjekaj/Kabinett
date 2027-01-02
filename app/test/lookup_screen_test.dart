import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/screens/lookup_screen.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';

Map<String, Object?> _source(String name, String host) => {
  'source': name,
  'site': 'https://$host/',
  'credit': name,
  'hosts': [host],
  'minIntervalMs': 50,
  'search': {
    'url': 'https://$host/s?q={query}',
    'items': 'data',
    'id': 'id',
    'name': 'name',
  },
  'detail': {'url': 'https://$host/d/{id}', 'id': 'id', 'name': 'name'},
};

final _type = TypeDef.fromJson({
  'formatVersion': 1,
  'id': '11111111-2222-4333-8444-555555555555',
  'version': 1,
  'name': 'Lamps',
  'card': {'title': 'name'},
  'thingFields': [
    {'key': 'name', 'label': 'Name', 'kind': 'text'},
  ],
  'copyFields': <Object?>[],
  'lookup': [
    _source('First', 'first.example.com'),
    _source('Second', 'second.example.com'),
  ],
});

void main() {
  testWidgets('the details of a result come from the source of the result', (
    tester,
  ) async {
    final net = Answers(
      (request) => LookupResponse(
        200,
        utf8.encode(
          jsonEncode(
            request.uri.path.startsWith('/d')
                ? {'id': '1', 'name': 'Detail'}
                : {
                    'data': [
                      {'id': '1', 'name': 'From ${request.uri.host}'},
                    ],
                  },
          ),
        ),
      ),
    );
    final app = await openServices(tester, transport: net);
    await showScreen(tester, app, LookupScreen(type: _type, text: 'lamp'));
    await tester.tap(find.text(texts.permit));
    await settle(tester);
    bool isSelected(String name) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, name))
        .selected;

    // The user says no to the second source.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Second'));
    await settle(tester);
    expect(find.textContaining('second.example.com'), findsOneWidget);
    await tester.tap(find.text(texts.cancel));
    await settle(tester);
    expect(isSelected('First'), isTrue);
    await tester.tap(find.text('From first.example.com'));
    await settle(tester);
    expect(find.text('Detail'), findsOneWidget);
    expect({for (final uri in net.asked) uri.host}, {'first.example.com'});
    await tester.tap(find.text(texts.back));
    await settle(tester);

    // The user says yes to the second source.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Second'));
    await settle(tester);
    await tester.tap(find.text(texts.permit));
    await settle(tester);
    expect(isSelected('Second'), isTrue);
    expect(find.text('From second.example.com'), findsOneWidget);
    expect(net.asked.last.host, 'second.example.com');
  });
}
