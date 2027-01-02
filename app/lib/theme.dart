import 'package:material_ui/material_ui.dart';

/// The colours that Material has no name for.
class KabinettColors extends ThemeExtension<KabinettColors> {
  const KabinettColors({
    required this.slot,
    required this.slotOutline,
    required this.line,
  });

  final Color slot;
  final Color slotOutline;
  final Color line;

  @override
  KabinettColors copyWith() => this;

  @override
  KabinettColors lerp(KabinettColors? other, double t) => other == null
      ? this
      : KabinettColors(
          slot: Color.lerp(slot, other.slot, t)!,
          slotOutline: Color.lerp(slotOutline, other.slotOutline, t)!,
          line: Color.lerp(line, other.line, t)!,
        );
}

/// The colours that a user can give to a collection.
const collectionColors = [
  0xFFB8391F, 0xFFC77B1E, 0xFF8A7A1F, 0xFF4B7A3A, 0xFF1F7A6B, //
  0xFF2B6C9B, 0xFF4A56A6, 0xFF7B4A9B, 0xFFA63F6E, 0xFF6A665E,
];

ThemeData kabinettTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = Color(dark ? 0xFF1F2A24 : 0xFFFAF8F3);
  final surface = Color(dark ? 0xFF28352E : 0xFFFFFFFF);
  final slot = Color(dark ? 0xFF2E3D34 : 0xFFEDE9DF);
  final text = Color(dark ? 0xFFF1E9D8 : 0xFF1D1C1A);
  final quiet = Color(dark ? 0xFFB9B7A3 : 0xFF6A665E);
  final accent = Color(dark ? 0xFFD0A557 : 0xFFB8391F);
  final onAccent = Color(dark ? 0xFF2A2008 : 0xFFFFFFFF);
  final outline = Color(dark ? 0xFF7F8F83 : 0xFF8A8475);
  final line = outline.withValues(alpha: 0.35);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: slot,
    onPrimaryContainer: text,
    secondary: accent,
    onSecondary: onAccent,
    secondaryContainer: slot,
    onSecondaryContainer: text,
    tertiary: accent,
    onTertiary: onAccent,
    error: Color(dark ? 0xFFFFB4A2 : 0xFF9E2A12),
    onError: Color(dark ? 0xFF3A0F05 : 0xFFFFFFFF),
    surface: background,
    onSurface: text,
    onSurfaceVariant: quiet,
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: surface,
    surfaceContainerHighest: slot,
    outline: outline,
    outlineVariant: line,
    surfaceTint: Colors.transparent,
    inverseSurface: text,
    onInverseSurface: background,
    // The message at the bottom has the ground of the other mode.
    inversePrimary: Color(dark ? 0xFFB8391F : 0xFFD0A557),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  TextStyle serif(TextStyle? style, double size) => style!.copyWith(
    fontFamily: 'Newsreader',
    fontSize: size,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.2,
  );
  final letters = base.textTheme.copyWith(
    displaySmall: serif(base.textTheme.displaySmall, 34),
    headlineMedium: serif(base.textTheme.headlineMedium, 28),
    headlineSmall: serif(base.textTheme.headlineSmall, 24),
    titleLarge: serif(base.textTheme.titleLarge, 22),
    titleMedium: serif(base.textTheme.titleMedium, 17),
  );
  const button = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
  );
  return base.copyWith(
    scaffoldBackgroundColor: background,
    textTheme: letters,
    dividerColor: line,
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    extensions: [KabinettColors(slot: slot, slotOutline: outline, line: line)],
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: letters.titleLarge!.copyWith(color: text),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        side: BorderSide(color: line),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: button,
        minimumSize: const Size(48, 48),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: button,
        minimumSize: const Size(48, 48),
        foregroundColor: text,
        side: BorderSide(color: outline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: button,
        minimumSize: const Size(48, 48),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: onAccent,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: button,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: background,
      selectedColor: slot,
      side: BorderSide(color: line),
      shape: button,
      showCheckmark: true,
      checkmarkColor: accent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: background,
      elevation: 0,
      indicatorColor: slot,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      titleTextStyle: letters.titleLarge!.copyWith(color: text),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    listTileTheme: ListTileThemeData(iconColor: quiet),
  );
}

extension ThemeParts on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get letters => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
  KabinettColors get cabinet => Theme.of(this).extension<KabinettColors>()!;

  /// The user selected a text so large that a row for two parts breaks words.
  bool get hasLargeText => MediaQuery.textScalerOf(this).scale(14) >= 14 * 1.5;

  /// Small text that supports a title.
  TextStyle get quiet =>
      Theme.of(this).textTheme.bodyMedium!
          .copyWith(color: Theme.of(this).colorScheme.onSurfaceVariant);
}

/// The icon of a type. An unknown name shows a neutral icon.
IconData typeIcon(String name) => switch (name) {
  'blocks' => Icons.extension_outlined,
  'book' => Icons.book_outlined,
  'book-open' => Icons.menu_book_outlined,
  'car' => Icons.directions_car_outlined,
  'cards' => Icons.style_outlined,
  'clapperboard' => Icons.movie_outlined,
  'coins' => Icons.paid_outlined,
  'dices' => Icons.casino_outlined,
  'disc' => Icons.album_outlined,
  'gamepad' => Icons.sports_esports_outlined,
  'gem' => Icons.diamond_outlined,
  'mail' => Icons.mail_outlined,
  'message-circle' => Icons.chat_bubble_outline,
  'person' => Icons.person_outline,
  'smile' => Icons.sentiment_satisfied_outlined,
  'trophy' => Icons.emoji_events_outlined,
  _ => Icons.category_outlined,
};

const typeIcons = [
  'shapes', 'cards', 'book', 'book-open', 'disc', 'clapperboard', //
  'gamepad', 'dices', 'blocks', 'car', 'person', 'smile', 'coins', 'mail',
  'gem', 'trophy', 'message-circle',
];
