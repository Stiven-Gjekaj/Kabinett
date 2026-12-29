import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/theme.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    test('each text is easy to read in ${brightness.name} mode', () {
      final colors = kabinettTheme(brightness).colorScheme;
      final slot = kabinettTheme(brightness).extension<KabinettColors>()!.slot;
      for (final (name, back) in [
        ('page', colors.surface),
        ('card', colors.surfaceContainerLow),
        ('slot', slot),
      ]) {
        for (final (text, color) in [
          ('text', colors.onSurface),
          ('quiet text', colors.onSurfaceVariant),
          ('accent', colors.primary),
          ('error', colors.error),
        ]) {
          expect(
            contrast(color, back),
            greaterThanOrEqualTo(4.5),
            reason: '$text on $name',
          );
        }
        expect(
          contrast(colors.outline, back),
          greaterThanOrEqualTo(3),
          reason: 'outline on $name',
        );
      }
      expect(
        contrast(colors.onPrimary, colors.primary),
        greaterThanOrEqualTo(4.5),
      );
      for (final color in [colors.onInverseSurface, colors.inversePrimary]) {
        expect(
          contrast(color, colors.inverseSurface),
          greaterThanOrEqualTo(4.5),
          reason: 'message at the bottom',
        );
      }
    });
  }
}
