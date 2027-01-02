import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/settings.dart';
import 'package:kabinett/platform/secrets.dart';

void main() {
  late File file;
  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('kabinett-settings');
    addTearDown(() => folder.delete(recursive: true));
    file = File('${folder.path}/settings.json');
  });

  test('a choice stays after a new start', () async {
    final first = await Settings.open(file);
    first
      ..currency = 'JPY'
      ..theme = 'dark'
      ..permitHosts('a', {'example.org'})
      ..permitHosts('b', {'example.com'});
    await first.saved;
    final second = await Settings.open(file);
    expect(second.currency, 'JPY');
    expect(second.theme, 'dark');
    expect(second.hostsOf('a'), {'example.org'});
    expect(second.hostsOf('c'), isEmpty);
  });

  test('a damaged file does not stop the app', () async {
    await file.writeAsString('{"theme": ');
    final settings = await Settings.open(file);
    expect(settings.theme, isNull);
    settings.theme = 'light';
    await settings.saved;
    expect((await Settings.open(file)).theme, 'light');
  });

  test('a value of a wrong kind counts as no value', () async {
    await file.writeAsString('{"syncOn": "yes", "theme": 4}');
    final settings = await Settings.open(file);
    expect(settings.syncOn, isFalse);
    expect(settings.theme, isNull);
  });

  test('the first name of a device is of use to a person', () {
    String name(String host, {bool isPhone = true, double side = 400}) =>
        deviceNameFrom(host, isPhone: isPhone, shortestSide: side);
    expect(name('Studio.local', isPhone: false), 'Studio');
    expect(name('pc-7', isPhone: false), 'pc-7');
    expect(name('localhost'), 'Phone');
    expect(name('localhost', side: 800), 'Tablet');
    expect(name(''), 'Phone');
    expect(name('localhost.localdomain', isPhone: false), 'Computer');
  });

  test('a damaged key of the sync counts as no key', () async {
    final secrets = MemorySecrets()..values['sync-key'] = 'not base64!';
    final box = SyncKeyBox(secrets);
    expect(await box.read(), isNull);
    await box.write(Uint8List.fromList([1, 2, 3]));
    expect(await box.read(), [1, 2, 3]);
  });

  test('the name of a lookup key holds its host', () {
    expect(lookupKeyName('a.example'), isNot(lookupKeyName('b.example')));
  });
}
