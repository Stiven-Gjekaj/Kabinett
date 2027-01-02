import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kabinett/data/ai.dart';
import 'package:kabinett/data/settings.dart';
import 'package:kabinett/l10n/texts.dart';
import 'package:kabinett/platform/secrets.dart';
import 'package:kabinett_core/kabinett_core.dart';

const _type = '''
{
  "formatVersion": 1,
  "id": "11111111-2222-4333-8444-555555555555",
  "version": 1,
  "name": "Lamps",
  "card": {"title": "name"},
  "thingFields": [
    {"key": "name", "label": "Name", "kind": "text"},
    {"key": "year", "label": "Year", "kind": "number"},
    {"key": "works", "label": "Works", "kind": "yes_no"},
    {"key": "colour", "label": "Colour", "kind": "choice",
     "options": ["Red", "Blue"]},
    {"key": "retail", "label": "Retail price", "kind": "number"},
    {"key": "genuine", "label": "Genuine", "kind": "yes_no"}
  ],
  "copyFields": []
}
''';

void main() {
  late Directory folder;
  late Settings settings;
  late MemorySecrets secrets;
  late TypeDef type;
  final photo = Uint8List.fromList(
    img.encodeJpg(img.Image(width: 40, height: 30)),
  );

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('kabinett-ai');
    settings = await Settings.open(File('${folder.path}/settings.json'));
    secrets = MemorySecrets()..values[aiKeyName] = 'test-key';
    type = TypeDef.parse(_type);
  });
  tearDown(() async {
    await settings.saved;
    await folder.delete(recursive: true);
  });

  AiClient answering(
    Object? body, {
    int status = 200,
    void Function(Uri, Map<String, String>, Object?)? seen,
  }) => AiClient(
    settings,
    secrets,
    send: (uri, headers, sent) async {
      seen?.call(uri, headers, sent);
      return (status, jsonEncode(body));
    },
  );

  test('it never asks for a price or for authenticity', () {
    expect(
      [for (final field in askedFields(type)) field.key],
      ['name', 'year', 'works', 'colour'],
    );
  });

  test('it keeps only the values that fit their fields', () {
    final values = readAnswer(
      askedFields(type),
      '{"name": "Tall lamp", "year": "not a year", "works": true, '
      '"colour": null, "retail": 900, "other": "x"}',
    );
    expect(values, {'name': 'Tall lamp', 'works': true});
  });

  test('an answer that is not JSON is a clear fault', () {
    expect(
      () => readAnswer(askedFields(type), 'Sorry.'),
      throwsA(isA<LookupException>()),
    );
  });

  test(
    'Claude gets the photo and the names, and the key stays in a header',
    () async {
      settings.aiProvider = 'anthropic';
      late Uri to;
      late Map<String, String> headers;
      late String sent;
      final client = answering(
        {
          'stop_reason': 'end_turn',
          'content': [
            {'type': 'text', 'text': '{"name": "Tall lamp"}'},
          ],
        },
        seen: (uri, head, body) {
          to = uri;
          headers = head;
          sent = jsonEncode(body);
        },
      );
      expect(await client.fill(type, photo), {'name': 'Tall lamp'});
      expect(to, Uri.parse('https://api.anthropic.com/v1/messages'));
      expect(headers['x-api-key'], 'test-key');
      expect(sent, isNot(contains('test-key')));
      expect(sent, contains('"image/jpeg"'));
      expect(sent, isNot(contains('retail')));
    },
  );

  test('the question names each part that goes out', () async {
    settings.aiProvider = 'ollama';
    settings.aiModel = 'my-model';
    final json = jsonDecode(_type) as Map<String, Object?>;
    final fields = json['thingFields']! as List<Object?>;
    (fields[1]! as Map<String, Object?>)
      ..['unit'] = 'my-unit'
      ..['help'] = 'my-help';
    (fields[3]! as Map<String, Object?>)['options'] = ['my-option'];
    var sent = '';
    await answering(
      {
        'message': {'content': '{}'},
      },
      seen: (_, _, body) => sent = jsonEncode(body),
    ).fill(TypeDef.fromJson(json), photo);
    final question = lookupTexts(const Locale('en')).aiSends(place: 'there');
    for (final (part, word) in [
      ('Lamps', 'name of the type'),
      ('Colour', 'names of its fields'),
      ('my-help', 'help'),
      ('my-option', 'options'),
      ('my-unit', 'units'),
      ('my-model', 'name of the model'),
    ]) {
      expect(sent, contains(part));
      expect(question, contains(word));
    }
  });

  test('a refusal gives no values', () {
    settings.aiProvider = 'anthropic';
    final client = answering({
      'stop_reason': 'refusal',
      'content': [
        {'type': 'text', 'text': '{"name": "Half"}'},
      ],
    });
    expect(client.fill(type, photo), throwsA(isA<LookupException>()));
  });

  test('OpenAI and Ollama answers have their own shape', () async {
    settings
      ..aiProvider = 'openai'
      ..aiModel = 'some-model';
    expect(
      await answering({
        'choices': [
          {
            'message': {'content': '{"year": 1960}'},
          },
        ],
      }).fill(type, photo),
      {'year': 1960},
    );
    settings.aiProvider = 'ollama';
    late Uri to;
    late Map<String, String> headers;
    final client = answering(
      {
        'message': {'content': '{"works": false}'},
      },
      seen: (uri, head, _) {
        to = uri;
        headers = head;
      },
    );
    expect(await client.fill(type, photo), {'works': false});
    expect(to.host, 'localhost');
    expect(headers, isEmpty);
  });

  test('a wrong key shows the reason of the provider', () {
    settings.aiProvider = 'anthropic';
    final client = answering({
      'error': {'message': 'invalid key'},
    }, status: 401);
    expect(
      client.fill(type, photo),
      throwsA(
        isA<LookupException>()
            .having((e) => e.problem, 'problem', LookupProblem.keyRefused)
            .having((e) => e.toString(), 'text', contains('invalid key')),
      ),
    );
  });

  test('no key sends nothing', () async {
    settings.aiProvider = 'anthropic';
    secrets.values.clear();
    var sent = false;
    final client = answering({}, seen: (_, _, _) => sent = true);
    await expectLater(
      client.fill(type, photo),
      throwsA(isA<LookupException>()),
    );
    expect(sent, isFalse);
  });
}
