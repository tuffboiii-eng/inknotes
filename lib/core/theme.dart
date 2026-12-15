import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Farb- und Typografie-Definitionen im Cupertino-Stil.
abstract final class AppColors {
  static const accent = Color(0xFF3E6FD8);
  static const accentDark = Color(0xFF6A93F0);

  static const groupedLight = Color(0xFFF2F2F7);
  static const groupedDark = Color(0xFF000000);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFF1C1C1E);
  static const sidebarLight = Color(0xFFF7F7FA);
  static const sidebarDark = Color(0xFF151517);
  static const separatorLight = Color(0x33000000);
  static const separatorDark = Color(0x33FFFFFF);
  static const destructive = Color(0xFFFF3B30);
}

extension ThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get accent => isDark ? AppColors.accentDark : AppColors.accent;
  Color get groupedBackground =>
      isDark ? AppColors.groupedDark : AppColors.groupedLight;
  Color get surface => isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
  Color get sidebarBackground =>
      isDark ? AppColors.sidebarDark : AppColors.sidebarLight;
  Color get separator =>
      isDark ? AppColors.separatorDark : AppColors.separatorLight;
  Color get label => isDark ? Colors.white : Colors.black;
  Color get secondaryLabel =>
      isDark ? const Color(0x99EBEBF5) : const Color(0x993C3C43);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final accent = dark ? AppColors.accentDark : AppColors.accent;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: brightness,
      ).copyWith(
        primary: accent,
        surface: dark ? AppColors.surfaceDark : AppColors.surfaceLight,
      );

  // Erzwingt iOS-Typografie (SF Pro auf dem Gerät) und iOS-Übergänge
  // auch beim Testen im Browser.
  final typography = Typography.material2021(platform: TargetPlatform.iOS);
  final textTheme = dark ? typography.white : typography.black;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    platform: TargetPlatform.iOS,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? AppColors.groupedDark
        : AppColors.groupedLight,
    textTheme: textTheme,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: dark ? AppColors.separatorDark : AppColors.separatorLight,
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: accent,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
      },
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xFF2C2C2E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 8,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? AppColors.surfaceDark : AppColors.surfaceLight,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? AppColors.surfaceDark : AppColors.groupedLight,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
  );
}
