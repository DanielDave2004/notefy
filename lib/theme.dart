import 'package:flutter/material.dart';
import 'package:notefy/storage.dart';

// Notefy uses one brand color in both light and dark mode.
const Color kPrimaryColor = Color(0xFFFFA000);
const Color kOnPrimaryColor = Color(0xFF2B1A00);

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

Future<void> loadThemeMode() async {
  final value = await loadThemePreference();
  themeNotifier.value = value == 'dark' ? ThemeMode.dark : ThemeMode.light;
}

Future<void> setThemeMode(ThemeMode mode) async {
  final next = mode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
  await saveThemePreference(next.name);
  themeNotifier.value = next;
}

Future<void> toggleTheme() async {
  await setThemeMode(
    themeNotifier.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
  );
}

// All the colors made from the main color
class NotefyColors {
  final Color background;
  final Color surface;
  final Color border;
  final Color muted; // dates, subtitles
  final Color text;
  final Color strong; // accent bars, stars, focus borders
  final Color soft; // text buttons, selected drawer item
  final Color selectedTint; // highlight behind the selected drawer item

  const NotefyColors({
    required this.background,
    required this.surface,
    required this.border,
    required this.muted,
    required this.text,
    required this.strong,
    required this.soft,
    required this.selectedTint,
  });

  factory NotefyColors.from(Color primary, Brightness brightness) {
    final hsl = HSLColor.fromColor(primary);
    final hue = hsl.hue;
    final sat = hsl.saturation.clamp(0.0, 0.9).toDouble();

    Color tone(double s, double l) {
      return HSLColor.fromAHSL(
        1,
        hue,
        s.clamp(0.0, 1.0).toDouble(),
        l.clamp(0.0, 1.0).toDouble(),
      ).toColor();
    }

    if (brightness == Brightness.dark) {
      return NotefyColors(
        background: tone(0.30, 0.065),
        surface: tone(0.32, 0.105),
        border: tone(0.30, 0.18),
        muted: tone(0.28, 0.66),
        text: tone(0.70, 0.92),
        strong: tone(sat, hsl.lightness + 0.08),
        soft: tone(sat, 0.72),
        selectedTint: tone(0.45, 0.16),
      );
    }

    return NotefyColors(
      background: tone(0.80, 0.955),
      surface: Colors.white,
      border: tone(0.55, 0.85),
      muted: tone(0.35, 0.36),
      text: tone(0.85, 0.09),
      strong: tone(sat, hsl.lightness - 0.08),
      soft: tone(sat, 0.28),
      selectedTint: tone(0.95, 0.90),
    );
  }
}

// ===== HELPERS =====

NotefyColors _colorsOf(BuildContext context) {
  final theme = Theme.of(context);
  return NotefyColors.from(theme.colorScheme.primary, theme.brightness);
}

// Border color that matches the current theme
Color borderColorOf(BuildContext context) => _colorsOf(context).border;

// Softer text color (dates, subtitles)
Color mutedColorOf(BuildContext context) => _colorsOf(context).muted;

// Highlight color behind the selected drawer item
Color selectedTintOf(BuildContext context) => _colorsOf(context).selectedTint;

// Text / icon color of the selected drawer item
Color selectedColorOf(BuildContext context) => _colorsOf(context).soft;

// "Today, 3:45 PM" / "Yesterday, 9:10 AM" / "Sep 20" / "Sep 20, 2025"
String formatDate(String millis) {
  final ms = int.tryParse(millis);
  if (ms == null) return '';

  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;

  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final ampm = d.hour >= 12 ? 'PM' : 'AM';
  final time = '$hour:$minute $ampm';

  if (diff == 0) return 'Today, $time';
  if (diff == 1) return 'Yesterday, $time';

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final date = '${months[d.month - 1]} ${d.day}';
  return d.year == now.year ? date : '$date, ${d.year}';
}

ThemeData buildTheme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final NotefyColors c = NotefyColors.from(kPrimaryColor, brightness);

  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: kPrimaryColor,
    brightness: brightness,
  ).copyWith(
    primary: kPrimaryColor,
    onPrimary: kOnPrimaryColor,
    secondary: c.strong,
    onSecondary: kOnPrimaryColor,
    secondaryContainer: kPrimaryColor,
    onSecondaryContainer: kOnPrimaryColor,
    tertiary: c.soft,
    surface: c.surface,
    onSurface: c.text,
  );

  OutlineInputBorder fieldBorder(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,

    // flat top bar that blends into the page
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: c.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: kPrimaryColor,
        foregroundColor: kOnPrimaryColor,
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.soft),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: kPrimaryColor,
      foregroundColor: kOnPrimaryColor,
      elevation: 3,
      extendedTextStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: TextStyle(color: c.muted),
      border: fieldBorder(c.border, 1),
      enabledBorder: fieldBorder(c.border, 1),
      focusedBorder: fieldBorder(c.strong, 2),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.strong,
      selectionHandleColor: c.strong,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: kPrimaryColor,
      elevation: 0,
      height: 68,
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      // A non-null transparent icon keeps the Material 3 thumb at its
      // full resting size in both the selected and unselected states.
      thumbIcon: const WidgetStatePropertyAll<Icon?>(
        Icon(Icons.circle, color: Colors.transparent, size: 0),
      ),
      thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected)
            ? kPrimaryColor
            : c.muted;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return Colors.transparent;
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      elevation: 0,
      backgroundColor: dark ? kPrimaryColor : c.text,
      actionTextColor: dark ? kOnPrimaryColor : kPrimaryColor,
      contentTextStyle: TextStyle(
        color: dark ? kOnPrimaryColor : c.background,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

// Shared snackbar layout: readable at normal text sizes without becoming
// unnecessarily tall when an action or a longer message is present.
void showNotefySnackBar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;

  final hasAction = action != null;

  // Flutter applies snackbar padding to both the message and the action.
  // Reduce it around action buttons so the default 48 dp touch target
  // doesn't make the snackbar taller than an ordinary message.
  final verticalPadding = hasAction ? 4.0 : 16.0;
  final minimumContentHeight = hasAction ? 48.0 : 24.0;

  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: verticalPadding,
      ),
      actionOverflowThreshold: 0.4,
      content: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minimumContentHeight),
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: Text(
            message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      duration: duration,
      action: action,
    ),
  );
}

// Sun / moon button
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return IconButton(
          tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
          icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
          onPressed: toggleTheme,
        );
      },
    );
  }
}
