import 'package:flutter/material.dart';

/// Set to false to turn the frosted-glass popups off (solid white dialogs, no BackdropFilter).
const bool kGlassDialogsEnabled = true;

/// Black scrim over every screen background image. Tune between 0.06 and 0.10.
const double kBackgroundScrimOpacity = 0.08;

/// Brand colours shared by the theme and the few screens that need them directly.
class AppColors {
  const AppColors._();

  static const Color brand = Color(0xFFC00000);
  static const Color brandHover = Color(0xFFA80000);
  static const Color brandPressed = Color(0xFF8A0000);
  static const Color ink = Color(0xFF1E1A19);
  static const Color muted = Color(0xFF6B6B6B);
  static const Color background = Color(0xFFFAF7F5);
  static const Color surface = Colors.white;
  static const Color outline = Color(0xFFE3DCD9);
  static const Color outlineStrong = Color(0xFF5C5C5C);
  static const Color error = Color(0xFFB3261E);
  static const Color placeholder = Color(0xFFF0EBE8);

  // Colour tables: ivory and lacquer red
  static const Color ivory = Color(0xFFFAF7F4);
  // White at 90%: the surface behind data on screens that have a background image
  static const Color contentSurface = Color(0xE6FFFFFF);
  static const Color tableBorder = Color(0xFFEAE2DA);
  static const Color rowDivider = Color(0xFFEADFD6);
  static const Color headerFill = Color(0xFFEFE3DA);
  static const Color headerText = Color(0xFF6E1B1B);
  static const Color headerRule = Color(0x8CC00000); // brand red at about 55%
  static const Color rowAlt = Color(0xFFFBF6F1);
  static const Color rowHover = Color(0xFFF7F0EA);
  static const Color rowNumber = Color(0xFF8A7F78);
  static const Color textSecondary = Color(0xFF7A6F69);
  static const Color link = Color(0xFF8E0000);
}

/// Status chip colours for the colour tables (background, text and dot).
class AppStatusTone {
  const AppStatusTone({required this.background, required this.foreground, required this.dot});

  final Color background;
  final Color foreground;
  final Color dot;

  static const ongoing = AppStatusTone(
    background: Color(0xFFFDEBC8),
    foreground: Color(0xFF8A5A00),
    dot: Color(0xFFE0A100),
  );
  static const done = AppStatusTone(
    background: Color(0xFFDDEFE3),
    foreground: Color(0xFF1F6B3D),
    dot: Color(0xFF2E9E5B),
  );
  static const problem = AppStatusTone(
    background: Color(0xFFF9DADA),
    foreground: Color(0xFFA31515),
    dot: Color(0xFFD93025),
  );
  static const neutral = AppStatusTone(
    background: Color(0xFFECE6E0),
    foreground: Color(0xFF5E554F),
    dot: Color(0xFF9A8F88),
  );
}

/// Corner radii used across the app.
class AppRadius {
  const AppRadius._();

  static const double dense = 12;
  static const double card = 20;
  static const double dialog = 24;
  static const double pill = 24;
  static const double chip = 999;
}

class AppTheme {
  const AppTheme._();

  /// Very light lift for large containers (one per table, never per row).
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0F1E1A19), blurRadius: 12, offset: Offset(0, 2)),
  ];

  static ThemeData get light {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.brand,
      onPrimary: Colors.white,
      secondary: AppColors.brand,
      onSecondary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      outline: AppColors.outline,
    );

    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: AppColors.outline)),
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          shape: WidgetStatePropertyAll(pillShape),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return AppColors.brand.withValues(alpha: 0.5);
            if (states.contains(WidgetState.pressed)) return AppColors.brandPressed;
            if (states.contains(WidgetState.hovered)) return AppColors.brandHover;
            return AppColors.brand;
          }),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          shape: WidgetStatePropertyAll(pillShape),
          foregroundColor: const WidgetStatePropertyAll(AppColors.ink),
          side: WidgetStateProperty.resolveWith((states) {
            final color = states.contains(WidgetState.hovered) ? AppColors.outlineStrong : AppColors.outline;
            return BorderSide(color: color);
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          shape: WidgetStatePropertyAll(pillShape),
          foregroundColor: const WidgetStatePropertyAll(AppColors.brand),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(AppColors.ink),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.brand,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        hintStyle: const TextStyle(color: Color(0xFF9E9E9E)),
        labelStyle: const TextStyle(color: AppColors.muted),
        floatingLabelStyle: const TextStyle(color: AppColors.brand),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        contentTextStyle: const TextStyle(fontSize: 15, color: AppColors.ink),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dense),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dense),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
