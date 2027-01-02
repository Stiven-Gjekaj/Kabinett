/// An amount in whole minor units, for example cents.
class Money {
  const Money(this.minor, this.currency);

  final int minor;
  final String currency;

  Map<String, Object?> toJson() => {'minor': minor, 'currency': currency};

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);
}

final _currencyPattern = RegExp(r'^[A-Z]{3}$');

/// Reads an amount. The amount and its currency are one value, so a merge
/// cannot mix the amount of one device with the currency of another.
Money? readMoney(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final minor = json['minor'];
  final currency = json['currency'];
  if (minor is! int || currency is! String) return null;
  return _currencyPattern.hasMatch(currency) ? Money(minor, currency) : null;
}

/// The currencies that do not have two digits after the point.
const _digits = {
  'BIF': 0, 'CLP': 0, 'DJF': 0, 'GNF': 0, 'ISK': 0, 'JPY': 0, 'KMF': 0, //
  'KRW': 0, 'PYG': 0, 'RWF': 0, 'UGX': 0, 'UYI': 0, 'VND': 0, 'VUV': 0,
  'XAF': 0, 'XOF': 0, 'XPF': 0,
  'BHD': 3, 'IQD': 3, 'JOD': 3, 'KWD': 3, 'LYD': 3, 'OMR': 3, 'TND': 3,
};

const _symbols = {
  '€': 'EUR',
  r'$': 'USD',
  '£': 'GBP',
  '¥': 'JPY',
  '₩': 'KRW',
  'zł': 'PLN',
};

int currencyDigits(String currency) => _digits[currency] ?? 2;

/// Writes an amount without its currency, for example 12.50.
String moneyText(Money money) {
  final digits = currencyDigits(money.currency);
  final sign = money.minor < 0 ? '-' : '';
  final text = '${money.minor.abs()}'.padLeft(digits + 1, '0');
  if (digits == 0) return '$sign$text';
  final at = text.length - digits;
  return '$sign${text.substring(0, at)}.${text.substring(at)}';
}

/// Reads an amount that a person typed. It never uses a number with a rounding
/// fault. Gives null if the text is not an amount.
Money? parseMoney(String typed, String currency) {
  var text = typed.trim();
  var unit = currency;
  final code = RegExp(r'^([A-Z]{3})\s*|\s*([A-Z]{3})$').firstMatch(text);
  if (code != null) {
    unit = code[1] ?? code[2]!;
    text = text.replaceRange(code.start, code.end, '').trim();
  }
  for (final MapEntry(:key, :value) in _symbols.entries) {
    if (!text.contains(key)) continue;
    // A dollar can be of many countries, and a yuan has the sign of a yen. So
    // keep the currency that is selected.
    final fits = switch (key) {
      r'$' => unit.endsWith('D'),
      '¥' => unit == 'CNY',
      _ => false,
    };
    if (!fits) unit = value;
    text = text.replaceAll(key, '').trim();
  }
  text = text.replaceAll(RegExp(r"[\s'\u00a0\u202f]"), '');
  final match = RegExp(r'^(-?)([\d.,]*\d)$').firstMatch(text);
  if (match == null) return null;
  final digits = currencyDigits(unit);
  final number = match[2]!;
  // The last mark is the decimal mark, if a correct number of digits follows.
  final mark = number.lastIndexOf(RegExp('[.,]'));
  var whole = number;
  var part = '';
  if (mark >= 0) {
    final after = number.length - mark - 1;
    final isRepeated = number[mark].allMatches(number).length > 1;
    final other = number[mark] == '.' ? ',' : '.';
    // A group of thousands cannot start with zero, so 0.500 is a half.
    final isSmall = mark == 0 || number.startsWith('0');
    if (!isRepeated &&
        (after != 3 || digits == 3 || isSmall || number.contains(other))) {
      whole = number.substring(0, mark);
      part = number.substring(mark + 1);
    }
  }
  if (!RegExp(r'^\d*$|^[1-9]\d{0,2}(\.\d{3})+$|^[1-9]\d{0,2}(,\d{3})+$')
      .hasMatch(whole)) {
    return null;
  }
  whole = whole.replaceAll(RegExp('[.,]'), '');
  part = part.replaceAll(RegExp(r'0+$'), '');
  if (part.length > digits || whole.length > 12) return null;
  final minor = int.tryParse('$whole${part.padRight(digits, '0')}');
  if (minor == null || !RegExp(r'^[A-Z]{3}$').hasMatch(unit)) return null;
  return Money(match[1]!.isEmpty ? minor : -minor, unit);
}
