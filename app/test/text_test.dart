import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/screens/set_screen.dart';
import 'package:kabinett/screens/type_editor_screen.dart';
import 'package:kabinett_core/kabinett_core.dart';

void main() {
  test('a pasted list gives numbers and names', () {
    final entries = entriesFromText(
      '1. River Fox\n'
      '#2 Stone Heron\n'
      '\n'
      'AB-012 - Ember Moth\n'
      '4/120\tOld Lantern\n'
      'Glass Beetle\n',
    );
    expect(
      [for (final e in entries) (e.number, e.label)],
      [
        ('1', 'River Fox'),
        ('2', 'Stone Heron'),
        ('AB-012', 'Ember Moth'),
        ('4/120', 'Old Lantern'),
        (null, 'Glass Beetle'),
      ],
    );
    expect({for (final e in entries) e.id}, hasLength(5));
  });

  test('a pasted list has a limit', () {
    final text = List.filled(maxChecklistEntries + 5, 'Name').join('\n');
    expect(entriesFromText(text), hasLength(maxChecklistEntries));
    expect(entriesFromText('x' * 900).single.label, hasLength(300));
  });

  test('each label gives a correct key that is not taken', () {
    expect(keyFor('Release date', const []), 'release_date');
    expect(keyFor('Release date', const ['release_date']), 'release_date2');
    for (final label in ['', '3D', '日本語', 'É' * 80, '__proto__', 'a-b/c']) {
      expect(isFieldKey(keyFor(label, const [])), isTrue, reason: label);
    }
  });
}
