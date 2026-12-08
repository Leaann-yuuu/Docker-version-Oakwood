import 'package:flutter/material.dart';

/// Unified Oakwood Emerald theme modes (Light & Dark).
enum AppPalette {
  emeraldLight,
  emeraldDark;

  String get key => isDark ? 'dark' : 'light';

  String get displayName => isDark ? 'Dark Mode' : 'Light Mode';

  String get subtitle =>
      isDark ? 'Deep Forest Obsidian · Low-Glare' : 'Oakwood Emerald · Clean Light';

  bool get isDark => this == AppPalette.emeraldDark;

  AppPalette get next =>
      isDark ? AppPalette.emeraldLight : AppPalette.emeraldDark;

  /// Migrates legacy 4-palette storage keys gracefully into Emerald Light / Dark.
  static AppPalette fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'dark':
      case 'obsidian':
      case 'emeralddark':
      case 'emerald_dark':
        return AppPalette.emeraldDark;
      case 'light':
      case 'emeraldlight':
      case 'emerald_light':
      case 'cobalt':
      case 'terracotta':
      case 'teal':
      default:
        return AppPalette.emeraldLight;
    }
  }
}

/// Complete semantic color tokens aligned with DESIGN_SYSTEM.md.
class AppPaletteColors {
  final AppPalette palette;
  final bool isDark;

  // Core Surfaces
  final Color bgApp;
  final Color bgCard;
  final Color bgSubtle;

  // Hero Gradient
  final Color heroFrom;
  final Color heroTo;

  // Brand Accents (Oakwood Emerald)
  final Color accent;
  final Color accentHover;
  final Color accentSoft;
  final Color accentText;

  // Typography & Borders
  final Color textMain;
  final Color textMuted;
  final Color borderSubtle;

  // Bottom Navigation
  final Color navBg;
  final Color navBadgeDot;

  // Notifications
  final Color notifUnreadBg;
  final Color notifUnreadBorder;
  final Color notifIconBg;
  final Color notifIconColor;
  final Color unreadDot;

  // Semantic Status Pills
  final Color authorizedPillBg;
  final Color authorizedPillText;
  final Color authorizedPillBorder;
  final Color exitPillBg;
  final Color exitPillText;
  final Color exitPillBorder;
  final Color pendingPillBg;
  final Color pendingPillText;
  final Color pendingPillBorder;
  final Color deniedPillBg;
  final Color deniedPillText;
  final Color deniedPillBorder;

  // Profile & Auth
  final Color avatarBg;
  final List<Color> loginBgColors;
  final Color loginCardBg;
  final Color loginCardBorder;
  final Color loginBtnBg;
  final Color loginBtnText;
  final Color swatchDotColor;

  const AppPaletteColors({
    required this.palette,
    required this.isDark,
    required this.bgApp,
    required this.bgCard,
    required this.bgSubtle,
    required this.heroFrom,
    required this.heroTo,
    required this.accent,
    required this.accentHover,
    required this.accentSoft,
    required this.accentText,
    required this.textMain,
    required this.textMuted,
    required this.borderSubtle,
    required this.navBg,
    required this.navBadgeDot,
    required this.notifUnreadBg,
    required this.notifUnreadBorder,
    required this.notifIconBg,
    required this.notifIconColor,
    required this.unreadDot,
    required this.authorizedPillBg,
    required this.authorizedPillText,
    required this.authorizedPillBorder,
    required this.exitPillBg,
    required this.exitPillText,
    required this.exitPillBorder,
    required this.pendingPillBg,
    required this.pendingPillText,
    required this.pendingPillBorder,
    required this.deniedPillBg,
    required this.deniedPillText,
    required this.deniedPillBorder,
    required this.avatarBg,
    required this.loginBgColors,
    required this.loginCardBg,
    required this.loginCardBorder,
    required this.loginBtnBg,
    required this.loginBtnText,
    required this.swatchDotColor,
  });

  /// 1. Oakwood Emerald Light (Default)
  static const emeraldLight = AppPaletteColors(
    palette: AppPalette.emeraldLight,
    isDark: false,
    bgApp: Color(0xFFF8FBF9),
    bgCard: Color(0xFFFFFFFF),
    bgSubtle: Color(0xFFF1F7F4),
    heroFrom: Color(0xFF065F46),
    heroTo: Color(0xFF059669),
    accent: Color(0xFF059669),
    accentHover: Color(0xFF047857),
    accentSoft: Color(0xFFECFDF5),
    accentText: Color(0xFF047857),
    textMain: Color(0xFF0F172A),
    textMuted: Color(0xFF475569),
    borderSubtle: Color(0xFFDCE7E1),
    navBg: Color(0xF2FFFFFF),
    navBadgeDot: Color(0xFFE11D48),
    notifUnreadBg: Color(0xFFECFDF5),
    notifUnreadBorder: Color(0xFFA7F3D0),
    notifIconBg: Color(0xFFD1FAE5),
    notifIconColor: Color(0xFF047857),
    unreadDot: Color(0xFF059669),
    authorizedPillBg: Color(0xFFECFDF5),
    authorizedPillText: Color(0xFF047857),
    authorizedPillBorder: Color(0xFFA7F3D0),
    exitPillBg: Color(0xFFEFF6FF),
    exitPillText: Color(0xFF1D4ED8),
    exitPillBorder: Color(0xFFBFDBFE),
    pendingPillBg: Color(0xFFFFFBEB),
    pendingPillText: Color(0xFFB45309),
    pendingPillBorder: Color(0xFFFDE68A),
    deniedPillBg: Color(0xFFFFF1F2),
    deniedPillText: Color(0xFFBE123C),
    deniedPillBorder: Color(0xFFFECDD3),
    avatarBg: Color(0xFF065F46),
    loginBgColors: [
      Color(0xFF042216),
      Color(0xFF065F46),
      Color(0xFF050806),
    ],
    loginCardBg: Color(0x8F06140E),
    loginCardBorder: Color(0x476EE7B7),
    loginBtnBg: Color(0xFF059669),
    loginBtnText: Color(0xFFFFFFFF),
    swatchDotColor: Color(0xFF059669),
  );

  /// 2. Oakwood Emerald Dark (Deep Forest Obsidian)
  static const emeraldDark = AppPaletteColors(
    palette: AppPalette.emeraldDark,
    isDark: true,
    bgApp: Color(0xFF050806),
    bgCard: Color(0xFF0B120E),
    bgSubtle: Color(0xFF121C16),
    heroFrom: Color(0xFF064E3B),
    heroTo: Color(0xFF047857),
    accent: Color(0xFF10B981),
    accentHover: Color(0xFF059669),
    accentSoft: Color(0x2610B981),
    accentText: Color(0xFF34D399),
    textMain: Color(0xFFF8FAFC),
    textMuted: Color(0xFF94A3B8),
    borderSubtle: Color(0xFF1B2D23),
    navBg: Color(0xF00B120E),
    navBadgeDot: Color(0xFFF43F5E),
    notifUnreadBg: Color(0xFF0E1B14),
    notifUnreadBorder: Color(0x5210B981),
    notifIconBg: Color(0x2610B981),
    notifIconColor: Color(0xFF34D399),
    unreadDot: Color(0xFF10B981),
    authorizedPillBg: Color(0x2610B981),
    authorizedPillText: Color(0xFF34D399),
    authorizedPillBorder: Color(0x5210B981),
    exitPillBg: Color(0x293B82F6),
    exitPillText: Color(0xFF93C5FD),
    exitPillBorder: Color(0x573B82F6),
    pendingPillBg: Color(0x29F59E0B),
    pendingPillText: Color(0xFFFCD34D),
    pendingPillBorder: Color(0x57F59E0B),
    deniedPillBg: Color(0x29F43F5E),
    deniedPillText: Color(0xFFFDA4AF),
    deniedPillBorder: Color(0x57F43F5E),
    avatarBg: Color(0xFF064E3B),
    loginBgColors: [
      Color(0xFF030604),
      Color(0xFF06281C),
      Color(0xFF050806),
    ],
    loginCardBg: Color(0xC20A100D),
    loginCardBorder: Color(0x4010B981),
    loginBtnBg: Color(0xFF059669),
    loginBtnText: Color(0xFFFFFFFF),
    swatchDotColor: Color(0xFF10B981),
  );

  static AppPaletteColors of(AppPalette palette) {
    return palette.isDark ? emeraldDark : emeraldLight;
  }
}

class AppColors {
  AppColors._();

  static AppPalette currentPalette = AppPalette.emeraldLight;

  static AppPaletteColors get palette => AppPaletteColors.of(currentPalette);

  // Dynamic getters backed by the active Emerald Light / Dark mode
  static Color get primary => palette.accent;
  static Color get primaryHover => palette.accentHover;
  static Color get primaryDark => palette.heroFrom;
  static Color get primaryLight => palette.accentSoft;
  static Color get primarySubtle => palette.notifUnreadBg;

  static Color get secondary => palette.heroTo;
  static Color get secondaryDark => palette.heroFrom;

  // Neutrals — Active Surfaces
  static Color get background => palette.bgApp;
  static Color get surface => palette.bgCard;
  static Color get surfaceMuted => palette.bgSubtle;
  static Color get divider => palette.borderSubtle;

  // Neutrals — Emerald Dark reference
  static const Color backgroundDark = Color(0xFF050806);
  static const Color surfaceDark = Color(0xFF0B120E);
  static const Color surfaceDarkElevated = Color(0xFF121C16);
  static const Color dividerDark = Color(0xFF1B2D23);

  // Text
  static Color get textPrimary => palette.textMain;
  static Color get textSecondary => palette.textMuted;
  static Color get textMuted => palette.textMuted;
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color textOnPrimary = Colors.white;

  // Semantic Status (aligned with DESIGN_SYSTEM.md)
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFE11D48);
  static const Color info = Color(0xFF2563EB);
}
