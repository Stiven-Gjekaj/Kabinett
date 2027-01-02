import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

void main() {
  test('An amount that a person typed is exact', () {
    void check(String typed, int? minor, [String unit = 'EUR']) {
      final money = parseMoney(typed, 'EUR');
      expect(money?.minor, minor, reason: typed);
      if (minor != null) expect(money!.currency, unit, reason: typed);
    }

    check('12.50', 1250);
    check('12,5', 1250);
    check('0.29', 29);
    check('1.234,56', 123456);
    check('1,234.56', 123456);
    check('1,234', 123400);
    check('1.234.567', 123456700);
    check('1 234,5', 123450);
    check("1'000", 100000);
    check('-3', -300);
    check('€ 5', 500);
    check('5 USD', 500, 'USD');
    check(r'$5', 500, 'USD');
    check('JPY 500', 500, 'JPY');
    check('KWD 1.234', 1234, 'KWD');
    check('12.500', 1250000);
    check('12.505,1', 1250510);
    check('1.2345', null);
    check('', null);
    check('abc', null);
    check('1.2.3,4,5', null);
    check('9999999999999', null);
  });

  test('A group of thousands does not start with zero', () {
    int? minor(String typed, [String unit = 'EUR']) =>
        parseMoney(typed, unit)?.minor;
    expect(minor('0.500'), 50);
    expect(minor('0,050'), 5);
    expect(minor('.500'), 50);
    expect(minor('-0.500'), -50);
    expect(minor('0.125'), null);
    expect(minor('0.500.000'), null);
    expect(minor('0.500', 'JPY'), null);
    expect(minor('0.500', 'KWD'), 500);
    expect(minor('1.500'), 150000);
    expect(minor('10.500'), 1050000);
  });

  test('An Australian dollar stays an Australian dollar', () {
    expect(parseMoney(r'$5', 'AUD')!.currency, 'AUD');
  });

  test('A sign of more than one currency keeps the selected currency', () {
    expect(parseMoney('¥50', 'CNY'), const Money(5000, 'CNY'));
    expect(parseMoney('¥50', 'JPY'), const Money(50, 'JPY'));
    expect(parseMoney('¥50', 'EUR'), const Money(50, 'JPY'));
    // The code next to the amount is clearer than the sign.
    expect(parseMoney('¥50 CNY', 'EUR'), const Money(5000, 'CNY'));
    expect(parseMoney(r'CAD $5', 'EUR'), const Money(500, 'CAD'));
  });

  test('An amount goes to text and back', () {
    for (final money in const [
      Money(5, 'EUR'),
      Money(-1250, 'EUR'),
      Money(500, 'JPY'),
      Money(1, 'KWD'),
    ]) {
      final back = parseMoney(moneyText(money), money.currency)!;
      expect(back.minor, money.minor);
    }
    expect(moneyText(const Money(5, 'EUR')), '0.05');
  });
}
