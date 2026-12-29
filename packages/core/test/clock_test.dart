import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

import 'support.dart';

const _a = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _b = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

void main() {
  test('each stamp is later than the stamp before it', () {
    final wall = TestWall();
    final clock = HybridClock(_a, wall: wall.call);
    var last = clock.next();
    for (var i = 0; i < 100; i++) {
      if (i == 50) wall.advance(const Duration(hours: -5));
      final next = clock.next();
      expect(next > last, isTrue);
      last = next;
    }
  });

  test('the text form sorts like the stamps', () {
    final stamps = [
      const Stamp(1, 0, _b),
      const Stamp(1, 0, _a),
      const Stamp(1, 300, _a),
      const Stamp(99999999, 2, _a),
      const Stamp(1700000000000, 0, _a),
    ];
    final byStamp = [...stamps]..sort();
    final byText = stamps.map((s) => '$s').toList()..sort();
    expect(byStamp.map((s) => '$s'), byText);
    expect(byText.map(Stamp.parse), byStamp);
  });

  test('a stamp of another device moves the clock forward', () {
    final wall = TestWall();
    final clock = HybridClock(_a, wall: wall.call);
    final other = Stamp(wall.now.millisecondsSinceEpoch + 5000, 7, _b);
    clock.see(other);
    expect(clock.next() > other, isTrue);
  });

  test('a stamp far in the future is refused', () {
    final wall = TestWall();
    final clock = HybridClock(_a, wall: wall.call);
    final now = wall.now.millisecondsSinceEpoch;
    clock.checkDrift(Stamp(now + 60000, 0, _b));
    expect(
      () => clock.checkDrift(Stamp(now + 3600000, 0, _b)),
      throwsA(isA<ClockDriftException>()),
    );
  });

  test('a broken stamp is refused', () {
    for (final text in ['', 'x', '0-0-$_a', '000000000001-000000-../..']) {
      expect(() => Stamp.parse(text), throwsFormatException);
    }
  });

  test('derived ids are the same on each device', () {
    expect(derivedId(['x', 'thing']), derivedId(['x', 'thing']));
    expect(derivedId(['x', 'thing']), isNot(derivedId(['x', 'copy'])));
    expect(isId(derivedId(['x'])), isTrue);
  });
}
