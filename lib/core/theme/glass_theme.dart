import 'package:flutter/material.dart';

/// Semantic theme colors for HotTea's minimal glassmorphic browser UI.
@immutable
class BrowserPalette extends ThemeExtension<BrowserPalette> {
  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color toolbarGlass;
  final Color tabBarGlass;
  final Color menuGlass;
  final Color addressBarBg;
  final Color addressBarFocusedBg;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSoft;
  final Color privateAccent;
  final Color privateSoft;
  final Color success;
  final Color danger;
  final Color dangerSoft;
  final Color hoverOverlay;
  final Color shadowColor;

  const BrowserPalette({
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.toolbarGlass,
    required this.tabBarGlass,
    required this.menuGlass,
    required this.addressBarBg,
    required this.addressBarFocusedBg,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.privateAccent,
    required this.privateSoft,
    required this.success,
    required this.danger,
    required this.dangerSoft,
    required this.hoverOverlay,
    required this.shadowColor,
  });

  static const BrowserPalette light = BrowserPalette(
    background: GlassTheme.backgroundDeep,
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF1F1EE),
    toolbarGlass: Color(0xDEFFFFFF),
    tabBarGlass: Color(0xD6F1F1EE),
    menuGlass: Color(0xF2FFFFFF),
    addressBarBg: Color(0xFFEFEFED),
    addressBarFocusedBg: Color(0xFFFFFFFF),
    border: GlassTheme.borderSubtle,
    borderStrong: GlassTheme.borderHighlight,
    textPrimary: GlassTheme.textPrimary,
    textSecondary: GlassTheme.textSecondary,
    textMuted: GlassTheme.textMuted,
    accent: GlassTheme.accentTea,
    accentSoft: GlassTheme.accentTeaGlow,
    privateAccent: GlassTheme.accentPrivate,
    privateSoft: GlassTheme.accentPrivateGlow,
    success: GlassTheme.accentEmerald,
    danger: GlassTheme.accentRose,
    dangerSoft: Color(0x14C83333),
    hoverOverlay: Color(0x0B1C1C1A),
    shadowColor: Color(0x0F000000),
  );

  static const BrowserPalette dark = BrowserPalette(
    background: Color(0xFF141413),
    surface: Color(0xFF1E1E1C),
    surfaceSubtle: Color(0xFF262624),
    toolbarGlass: Color(0xDE1C1C1A),
    tabBarGlass: Color(0xD6141413),
    menuGlass: Color(0xF2222220),
    addressBarBg: Color(0xFF262624),
    addressBarFocusedBg: Color(0xFF1E1E1C),
    border: Color(0xFF2E2E2B),
    borderStrong: Color(0xFF42423E),
    textPrimary: Color(0xFFECECE8),
    textSecondary: Color(0xFFA3A29D),
    textMuted: Color(0xFF73726D),
    accent: Color(0xFFD07D36),
    accentSoft: Color(0x24D07D36),
    privateAccent: Color(0xFF9D8EC7),
    privateSoft: Color(0x249D8EC7),
    success: Color(0xFF22C55E),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0x24EF4444),
    hoverOverlay: Color(0x14FFFFFF),
    shadowColor: Color(0x38000000),
  );

  @override
  BrowserPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceSubtle,
    Color? toolbarGlass,
    Color? tabBarGlass,
    Color? menuGlass,
    Color? addressBarBg,
    Color? addressBarFocusedBg,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSoft,
    Color? privateAccent,
    Color? privateSoft,
    Color? success,
    Color? danger,
    Color? dangerSoft,
    Color? hoverOverlay,
    Color? shadowColor,
  }) {
    return BrowserPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      toolbarGlass: toolbarGlass ?? this.toolbarGlass,
      tabBarGlass: tabBarGlass ?? this.tabBarGlass,
      menuGlass: menuGlass ?? this.menuGlass,
      addressBarBg: addressBarBg ?? this.addressBarBg,
      addressBarFocusedBg: addressBarFocusedBg ?? this.addressBarFocusedBg,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      privateAccent: privateAccent ?? this.privateAccent,
      privateSoft: privateSoft ?? this.privateSoft,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      hoverOverlay: hoverOverlay ?? this.hoverOverlay,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  @override
  BrowserPalette lerp(ThemeExtension<BrowserPalette>? other, double t) {
    if (other is! BrowserPalette) return this;
    return BrowserPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      toolbarGlass: Color.lerp(toolbarGlass, other.toolbarGlass, t)!,
      tabBarGlass: Color.lerp(tabBarGlass, other.tabBarGlass, t)!,
      menuGlass: Color.lerp(menuGlass, other.menuGlass, t)!,
      addressBarBg: Color.lerp(addressBarBg, other.addressBarBg, t)!,
      addressBarFocusedBg: Color.lerp(addressBarFocusedBg, other.addressBarFocusedBg, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      privateAccent: Color.lerp(privateAccent, other.privateAccent, t)!,
      privateSoft: Color.lerp(privateSoft, other.privateSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      hoverOverlay: Color.lerp(hoverOverlay, other.hoverOverlay, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
    );
  }
}

/// Centralized design system and theme builder for HotTea.
class GlassTheme {
  // --- PRIMARY LIGHT PALETTE TOKENS ---
  /// Warm off-white main background (#F7F7F5).
  static const Color backgroundDeep = Color(0xFFF7F7F5);

  /// Crisp white primary surface.
  static const Color backgroundCharcoal = Color(0xFFFFFFFF);
  static const Color charcoal = Color(0xFFFFFFFF);

  /// Soft neutral secondary background.
  static const Color backgroundTertiary = Color(0xFFF1F1EE);

  /// Translucent light surface for contextual menus and floating controls.
  static const Color surfaceGlass = Color(0xEBFFFFFF);

  /// Translucent white surface for browser toolbars.
  static const Color surfaceGlassDense = Color(0xDEFFFFFF);

  /// Soft neutral gray-white recessed surface for address bars.
  static const Color surfaceGlassDark = Color(0xFFEFEFED);

  /// Clean surface for modals and sheets.
  static const Color surfaceGlassModal = Color(0xFFFFFFFF);

  /// Subtle hover tint.
  static const Color surfaceGlassHover = Color(0x0B1C1C1A);

  /// Subtle light gray hairline border.
  static const Color borderSubtle = Color(0xFFE4E4E0);

  /// Emphasized border for active/focused states.
  static const Color borderHighlight = Color(0xFFCBCBC4);

  /// Link and subtle informational color.
  static const Color accentIcyBlue = Color(0xFF2563EB);
  static const Color accentIcyBlueGlow = Color(0x1A2563EB);

  /// HotTea warm tea accent (#B46522).
  static const Color accentTea = Color(0xFFB46522);
  static const Color accentTeaLight = Color(0xFFD48B47);
  static const Color accentTeaGlow = Color(0x17B46522);

  /// Restrained private-browsing slate violet.
  static const Color accentPrivate = Color(0xFF5B4B8A);
  static const Color accentPrivateGlow = Color(0x145B4B8A);

  /// Semantic status colors.
  static const Color accentEmerald = Color(0xFF15803D);
  static const Color accentRose = Color(0xFFC83333);

  // --- TYPOGRAPHY COLORS ---
  static const Color textPrimary = Color(0xFF1C1C1A);
  static const Color textSecondary = Color(0xFF5C5B57);
  static const Color textMuted = Color(0xFF8C8B85);

  // --- BLUR METRICS ---
  static const double blurLow = 8.0;
  static const double blurStandard = 12.0;
  static const double blurModal = 16.0;
  static const double blurHeavy = 18.0;

  // --- CORNER RADII ---
  static const double radiusSm = 7.0;
  static const double radiusMd = 10.0;
  static const double radiusLg = 14.0;
  static const double radiusFull = 999.0;

  // --- INTERACTION TIMING ---
  static const Duration animFast = Duration(milliseconds: 120);
  static const Duration animStandard = Duration(milliseconds: 180);

  /// Resolves the active [BrowserPalette] from [BuildContext].
  static BrowserPalette of(BuildContext context) {
    return Theme.of(context).extension<BrowserPalette>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? BrowserPalette.dark
            : BrowserPalette.light);
  }

  /// Builds HotTea's primary light [ThemeData].
  static ThemeData buildLightTheme() => _buildTheme(Brightness.light, BrowserPalette.light);

  /// Builds HotTea's supporting dark [ThemeData].
  static ThemeData buildDarkTheme() => _buildTheme(Brightness.dark, BrowserPalette.dark);

  static ThemeData _buildTheme(Brightness brightness, BrowserPalette p) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: brightness,
      surface: p.surface,
      primary: p.accent,
      onSurface: p.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: p.background,
      dividerColor: p.border,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: p.textPrimary,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.menuGlass,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: p.shadowColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: p.border, width: 1),
        ),
        textStyle: TextStyle(
          fontSize: 13,
          color: p.textPrimary,
          fontWeight: FontWeight.w400,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: p.shadowColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        textStyle: TextStyle(
          fontSize: 11.5,
          color: brightness == Brightness.light ? Colors.white : p.textPrimary,
        ),
        decoration: BoxDecoration(
          color: brightness == Brightness.light
              ? const Color(0xE61C1C1A)
              : const Color(0xF22E2E2B),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xF21C1C1A),
        contentTextStyle: const TextStyle(fontSize: 12.5, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Creates a restrained glass or clean surface [BoxDecoration].
  static BoxDecoration glassDecoration({
    Color? color,
    BorderRadius? borderRadius,
    Color? borderColor,
    double borderWidth = 1.0,
    bool topHighlight = false,
    List<BoxShadow>? shadows,
  }) {
    final effectiveColor = color ?? surfaceGlass;
    final effectiveBorder = borderColor ?? borderSubtle;

    return BoxDecoration(
      color: effectiveColor,
      borderRadius: borderRadius ?? BorderRadius.circular(radiusMd),
      border: Border.all(color: effectiveBorder, width: borderWidth),
      boxShadow: shadows ??
          const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
    );
  }
}
