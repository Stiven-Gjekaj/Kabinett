import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/src/noise.dart';
import 'package:kabinett_core/src/sealed_file.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:test/test.dart';

Uint8List hex(String text) => Uint8List.fromList([
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
]);

/// A public vector of the protocol, from the project "cacophony".
const vector = (
  prologue: '4a6f686e2047616c74',
  initStatic:
      'e61ef9919cde45dd5f82166404bd08e38bceb5dfdfded0a34c8df7ed542214d1',
  initEphemeral:
      '893e28b9dc6ca8d611ab664754b8ceb7bac5117349a4439a6b0569da977c464a',
  respStatic:
      '4a3acbfdb163dec651dfa3194dece676d437029c62a408b4c5ea9114246e4893',
  respEphemeral:
      'bbdb4cdbd309f1a1f2e1456967fe288cadd6f712d65dc7b7793d5e63da6b375b',
  hash: 'c8e5f64e846193be2a834104c2a009868d6c9f3bd3c186299888b488b2f1f58e',
  messages: [
    (
      '4c756477696720766f6e204d69736573',
      'ca35def5ae56cec33dc2036731ab14896bc4c75dbb07a61f879f8e3afa4c79444c756477696720766f6e204d69736573',
    ),
    (
      '4d757272617920526f746862617264',
      '95ebc60d2b1fa672c1f46a8aa265ef51bfe38e7ccb39ec5be34069f14480884381cbad1f276e038c48378ffce2b65285e08d6b68aaa3629a5a8639392490e5b9bd5269c2f1e4f488ed8831161f19b7815528f8982ffe09be9b5c412f8a0db50f8814c7194e83f23dbd8d162c9326ad',
    ),
    (
      '462e20412e20486179656b',
      'c7195ffacac1307ff99046f219750fc47693e23c3cb08b89c2af808b444850a80ae475b9df0f169ae80a89be0865b57f58c9fea0d4ec82a286427402f113e4b6ae769a1d95941d49b25030',
    ),
    (
      '4361726c204d656e676572',
      '96763ed773f8e47bb3712f0e29b3060ffc956ffc146cee53d5e1df',
    ),
    (
      '4a65616e2d426170746973746520536179',
      '3e40f15f6f3a46ae446b253bf8b1d9ffb6ed9b174d272328ff91a7e2e5c79c07f5',
    ),
    (
      '457567656e2042f6686d20766f6e2042617765726b',
      'eb3f3515110702e047a6c9da4478b6ead94873c11c0f2d710ddb3f09fce024b3a58502ae3f',
    ),
  ],
);

void main() {
  late SodiumSumo sodium;
  setUpAll(() async => sodium = await SodiumSumoInit.init());

  NoiseHandshake side(bool initiator, {Uint8List? prologue}) => NoiseHandshake(
    sodium,
    initiator: initiator,
    keys: NoiseKeys.fromSecret(
      sodium,
      hex(initiator ? vector.initStatic : vector.respStatic),
    ),
    prologue: prologue ?? hex(vector.prologue),
    ephemeralForTests: NoiseKeys.fromSecret(
      sodium,
      hex(initiator ? vector.initEphemeral : vector.respEphemeral),
    ),
  );

  test('each message agrees with the public test vector', () {
    final a = side(true);
    final b = side(false);
    for (var i = 0; i < 3; i++) {
      final (text, sealed) = vector.messages[i];
      final (from, to) = i.isEven ? (a, b) : (b, a);
      final message = from.write(hex(text));
      expect(message, hex(sealed), reason: 'message $i');
      expect(to.read(message), hex(text));
    }
    final ca = a.finish();
    final cb = b.finish();
    expect(ca.handshakeHash, hex(vector.hash));
    expect(cb.handshakeHash, hex(vector.hash));
    for (var i = 3; i < 6; i++) {
      final (text, sealed) = vector.messages[i];
      final (from, to) = i.isEven ? (ca, cb) : (cb, ca);
      final message = from.seal(hex(text));
      expect(message, hex(sealed), reason: 'message $i');
      expect(to.open(message), hex(text));
    }
  });

  test('a changed, repeated, or reordered message is refused', () {
    final a = side(true);
    final b = side(false);
    b.read(a.write(Uint8List(0)));
    a.read(b.write(Uint8List(0)));
    b.read(a.write(Uint8List(0)));
    final ca = a.finish();
    final cb = b.finish();
    final one = ca.seal(Uint8List.fromList([1]));
    final two = ca.seal(Uint8List.fromList([2]));
    final broken = Uint8List.fromList(one)..[0] ^= 1;
    expect(() => cb.open(broken), throwsA(isA<NoiseException>()));
    expect(() => cb.open(two), throwsA(isA<NoiseException>()));
    expect(cb.open(one), [1]);
    expect(() => cb.open(one), throwsA(isA<NoiseException>()));
    expect(cb.open(two), [2]);
  });

  test('a different start of the protocol does not connect', () {
    final a = side(true);
    final b = side(false, prologue: Uint8List.fromList([9]));
    b.read(a.write(Uint8List(0)));
    expect(() => a.read(b.write(Uint8List(0))), throwsA(isA<NoiseException>()));
  });

  test('a message out of turn or with a zero key is refused', () {
    expect(
      () => side(false).write(Uint8List(0)),
      throwsA(isA<NoiseException>()),
    );
    final b = side(false);
    b.read(Uint8List(32));
    expect(() => b.write(Uint8List(0)), throwsA(isA<NoiseException>()));
    expect(
      () => side(false).read(Uint8List(5)),
      throwsA(isA<NoiseException>()),
    );
  });

  group('a file with a password', () {
    late Directory folder;
    late File plain;
    late File sealed;
    late File out;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('kabinett');
      plain = File('${folder.path}/plain')
        ..writeAsBytesSync(List.generate(200000, (i) => i % 251));
      sealed = File('${folder.path}/sealed');
      out = File('${folder.path}/out');
      await sealFile(sodium, plain, sealed, 'correct horse');
    });
    tearDown(() => folder.delete(recursive: true));

    test('opens with the password', () async {
      expect(await isSealedFile(sealed), isTrue);
      expect(await isSealedFile(plain), isFalse);
      await openSealedFile(sodium, sealed, out, 'correct horse');
      expect(out.readAsBytesSync(), plain.readAsBytesSync());
    });

    test('does not open with a wrong password', () async {
      await expectLater(
        openSealedFile(sodium, sealed, out, 'wrong'),
        throwsA(isA<WrongPasswordException>()),
      );
      expect(out.existsSync(), isFalse);
    });

    test('does not open if someone cut or changed it', () async {
      final bytes = sealed.readAsBytesSync();
      for (final bad in [
        bytes.sublist(0, bytes.length - 70000),
        bytes.sublist(0, 20),
        Uint8List.fromList(bytes)..[1000] ^= 1,
      ]) {
        sealed.writeAsBytesSync(bad);
        await expectLater(
          openSealedFile(sodium, sealed, out, 'correct horse'),
          throwsA(isA<WrongPasswordException>()),
        );
        expect(out.existsSync(), isFalse);
      }
    });
  });
}
