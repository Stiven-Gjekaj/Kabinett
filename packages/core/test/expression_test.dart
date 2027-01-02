import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

Object? run(String source, [Map<String, Object?> values = const {}]) =>
    Expression.parse(source).evaluate((key) => values[key]);

void main() {
  test('arithmetic has the usual order', () {
    expect(run('1 + 2 * 3'), 7);
    expect(run('(1 + 2) * 3'), 9);
    expect(run('10 - 2 - 3'), 5);
    expect(run('-2 + 5'), 3);
    expect(run('7 / 2'), 3.5);
  });

  test('text joins and compares', () {
    expect(run('a & " #" & b', {'a': 'Base', 'b': 4}), 'Base #4');
    expect(run('a == "x"', {'a': 'x'}), true);
    expect(run('a > 3', {'a': 4}), true);
  });

  test('the functions work', () {
    expect(run('if(a > 5, "big", "small")', {'a': 9}), 'big');
    expect(run('round(10 / 3, 2)'), 3.33);
    expect(run('year(d) + 1', {'d': '1999-01-09'}), 2000);
  });

  test('a missing value or a division by zero gives no value', () {
    expect(run('a * 2'), null);
    expect(run('1 / 0'), null);
    expect(run('a + 1', {'a': 'text'}), null);
    expect(run('"x" & a'), 'x');
  });

  test('hostile formulas are refused', () {
    for (final source in [
      '',
      '1 +',
      'a b',
      'system("x")',
      'a.b',
      'a[0]',
      r'$a',
      'if(1)',
      '${'(' * 100}1${')' * 100}',
      '${'-' * 100}1',
      '1${'+1' * 400}',
      'a; b',
      '"open',
    ]) {
      expect(
        () => Expression.parse(source),
        throwsA(isA<ExpressionException>()),
        reason: source,
      );
    }
  });

  test('a text result has a limit', () {
    final long = 'x' * 1500;
    final result = run('a & a & a', {'a': long})! as String;
    expect(result.length, lessThanOrEqualTo(2000));
  });

  test('A number of places that is not finite gives no value', () {
    final large = '9' * 200;
    expect(run('round(1.5, $large * $large)'), null);
    expect(run('round(1.5, 0 - $large * $large)'), null);
  });
}
