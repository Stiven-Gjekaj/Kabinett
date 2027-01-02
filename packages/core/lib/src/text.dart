/// Shows a stored value as text for the user.
String displayText(Object? value) => switch (value) {
  null => '',
  true => 'Yes',
  false => 'No',
  final double number
      when number == number.roundToDouble() && number.abs() < 1e15 =>
    number.toInt().toString(),
  final List<Object?> list => list.map(displayText).join(', '),
  _ => value.toString(),
};

const _from =
    'àáâãäåāăąçćĉċčďđèéêëēĕėęěĝğġģĥħìíîïĩīĭįıĵķĺļľŀłñńņňòóôõöøōŏő'
    'ŕŗřśŝşšţťŧùúûüũūŭůűųŵýÿŷźżž';
const _to =
    'aaaaaaaaacccccddeeeeeeeeegggghhiiiiiiiiijklllllnnnnooooooooo'
    'rrrsssstttuuuuuuuuuuwyyyzzz';

final Map<int, String> _plain = {
  for (var i = 0; i < _from.length; i++) _from.codeUnitAt(i): _to[i],
  'ß'.codeUnitAt(0): 'ss',
  'æ'.codeUnitAt(0): 'ae',
  'œ'.codeUnitAt(0): 'oe',
};

final _spaces = RegExp(r'\s+');

/// Removes the difference in case, extra spaces, and accents.
///
/// The duplicate warning compares text in this form.
String foldText(String text) {
  final out = StringBuffer();
  for (final unit in text.toLowerCase().codeUnits) {
    // These are the combining accents of a letter in two parts.
    if (unit >= 0x300 && unit <= 0x36f) continue;
    final plain = _plain[unit];
    plain == null ? out.writeCharCode(unit) : out.write(plain);
  }
  return out.toString().replaceAll(_spaces, ' ').trim();
}

final _wordAlone = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}ー]',
  unicode: true,
);

/// The form of a text in the index of the search.
///
/// Chinese and Japanese have no spaces between the words. So each sign is a
/// word of its own, and a search finds a part of a name.
String indexText(String text) =>
    foldText(text).replaceAllMapped(_wordAlone, (sign) => ' ${sign[0]} ');
