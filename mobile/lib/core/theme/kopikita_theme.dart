import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color tokens synchronized 1:1 with `docs/DESIGN.md` and `tokens.css`.
class KopiKitaColors {
  const KopiKitaColors._();

  static const mangoTango = Color(0xFFFF7F43);
  static const mango700 = Color(0xFFB84214);
  static const linen = Color(0xFFFFEEE6);
  static const linenSubtle = Color(0xFFFFF7F3);
  static const newCar = Color(0xFF254DD1);
  static const lightCobalt = Color(0xFF85A5F2);
  static const espressoInk = Color(0xFF171412);
  static const darkCanvas = Color(0xFF141110);
  static const darkSurface = Color(0xFF1F1B19);
  static const darkSurfaceSubtle = Color(0xFF282320);
  static const warmWhite = Color(0xFFFAF6F3);
  static const mutedLight = Color(0xFF5C4F47);
  static const mutedDark = Color(0xFFBEB2AA);
  static const outlineLight = Color(0xFFE2DAD5);
  static const outlineDark = Color(0xFF3A332F);
  static const errorLight = Color(0xFFB42318);
  static const errorDark = Color(0xFFFDA29B);
  static const ticketBg = Color(0xFF171412);
  static const ticketBorder = Color(0xFF3A332F);
}

@immutable
class KopiKitaStatusStyle {
  const KopiKitaStatusStyle({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;

  KopiKitaStatusStyle lerp(KopiKitaStatusStyle other, double t) {
    return KopiKitaStatusStyle(
      foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      background: Color.lerp(background, other.background, t) ?? background,
      border: Color.lerp(border, other.border, t) ?? border,
    );
  }
}

@immutable
class KopiKitaStatusColors extends ThemeExtension<KopiKitaStatusColors> {
  const KopiKitaStatusColors({
    required this.menunggu,
    required this.diproses,
    required this.siapDiambil,
    required this.selesai,
    required this.dibatalkan,
  });

  final KopiKitaStatusStyle menunggu;
  final KopiKitaStatusStyle diproses;
  final KopiKitaStatusStyle siapDiambil;
  final KopiKitaStatusStyle selesai;
  final KopiKitaStatusStyle dibatalkan;

  static const light = KopiKitaStatusColors(
    menunggu: KopiKitaStatusStyle(
      foreground: Color(0xFF9A3412),
      background: Color(0xFFFFF4ED),
      border: Color(0xFFFFCBA8),
    ),
    diproses: KopiKitaStatusStyle(
      foreground: Color(0xFF1A379B),
      background: Color(0xFFE8EFFE),
      border: Color(0xFFB4C8FA),
    ),
    siapDiambil: KopiKitaStatusStyle(
      foreground: Color(0xFF115E3B),
      background: Color(0xFFE4F8EE),
      border: Color(0xFF9EE6C3),
    ),
    selesai: KopiKitaStatusStyle(
      foreground: Color(0xFF443B36),
      background: Color(0xFFEFEAE7),
      border: Color(0xFFD6CDC7),
    ),
    dibatalkan: KopiKitaStatusStyle(
      foreground: Color(0xFFB42318),
      background: Color(0xFFFDECEB),
      border: Color(0xFFF8B4AE),
    ),
  );

  static const dark = KopiKitaStatusColors(
    menunggu: KopiKitaStatusStyle(
      foreground: Color(0xFFFFB085),
      background: Color(0xFF3B2012),
      border: Color(0xFF6E381C),
    ),
    diproses: KopiKitaStatusStyle(
      foreground: Color(0xFFA3BEFF),
      background: Color(0xFF15234D),
      border: Color(0xFF2B4696),
    ),
    siapDiambil: KopiKitaStatusStyle(
      foreground: Color(0xFF6EE7B7),
      background: Color(0xFF103324),
      border: Color(0xFF1F6346),
    ),
    selesai: KopiKitaStatusStyle(
      foreground: Color(0xFFD6CDC7),
      background: Color(0xFF2B2623),
      border: Color(0xFF473F3B),
    ),
    dibatalkan: KopiKitaStatusStyle(
      foreground: Color(0xFFFDA29B),
      background: Color(0xFF3D1618),
      border: Color(0xFF7A271A),
    ),
  );

  @override
  KopiKitaStatusColors copyWith({
    KopiKitaStatusStyle? menunggu,
    KopiKitaStatusStyle? diproses,
    KopiKitaStatusStyle? siapDiambil,
    KopiKitaStatusStyle? selesai,
    KopiKitaStatusStyle? dibatalkan,
  }) =>
      KopiKitaStatusColors(
        menunggu: menunggu ?? this.menunggu,
        diproses: diproses ?? this.diproses,
        siapDiambil: siapDiambil ?? this.siapDiambil,
        selesai: selesai ?? this.selesai,
        dibatalkan: dibatalkan ?? this.dibatalkan,
      );

  @override
  KopiKitaStatusColors lerp(
    covariant KopiKitaStatusColors? other,
    double t,
  ) {
    if (other is! KopiKitaStatusColors) {
      return this;
    }
    return KopiKitaStatusColors(
      menunggu: menunggu.lerp(other.menunggu, t),
      diproses: diproses.lerp(other.diproses, t),
      siapDiambil: siapDiambil.lerp(other.siapDiambil, t),
      selesai: selesai.lerp(other.selesai, t),
      dibatalkan: dibatalkan.lerp(other.dibatalkan, t),
    );
  }
}

/// Shared typography helpers for KopiKita (`Outfit`, `Work Sans`, `JetBrains Mono`).
class KopiKitaTypography {
  const KopiKitaTypography._();

  /// Can be disabled in headless widget/unit tests where font asset files
  /// are not bundled or network fetching is disabled.
  static bool useRuntimeGoogleFonts = true;

  static TextStyle pickupCode({
    Color? color,
    double fontSize = 32,
  }) {
    return _jetBrainsMono(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: fontSize * 0.14,
      color: color ?? KopiKitaColors.linen,
    );
  }

  static TextStyle tabular(TextStyle? base) {
    return (base ?? _workSans(fontWeight: FontWeight.w600)).copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }
}

TextTheme _workSansTextTheme([TextTheme? base]) {
  if (KopiKitaTypography.useRuntimeGoogleFonts) {
    return GoogleFonts.workSansTextTheme(base);
  }
  return base ?? Typography.material2021().black;
}

TextStyle _workSans({
  double? fontSize,
  double? height,
  FontWeight? fontWeight,
  Color? color,
}) {
  if (KopiKitaTypography.useRuntimeGoogleFonts) {
    return GoogleFonts.workSans(
      fontSize: fontSize,
      height: height,
      fontWeight: fontWeight,
      color: color,
    );
  }
  return TextStyle(
    fontFamily: 'Work Sans',
    fontSize: fontSize,
    height: height,
    fontWeight: fontWeight,
    color: color,
  );
}

TextStyle _outfit({
  double? fontSize,
  double? height,
  FontWeight? fontWeight,
  Color? color,
}) {
  if (KopiKitaTypography.useRuntimeGoogleFonts) {
    return GoogleFonts.outfit(
      fontSize: fontSize,
      height: height,
      fontWeight: fontWeight,
      color: color,
    );
  }
  return TextStyle(
    fontFamily: 'Outfit',
    fontSize: fontSize,
    height: height,
    fontWeight: fontWeight,
    color: color,
  );
}

TextStyle _jetBrainsMono({
  double? fontSize,
  double? height,
  double? letterSpacing,
  FontWeight? fontWeight,
  Color? color,
}) {
  if (KopiKitaTypography.useRuntimeGoogleFonts) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      height: height,
      letterSpacing: letterSpacing,
      fontWeight: fontWeight,
      color: color,
    );
  }
  return TextStyle(
    fontFamily: 'JetBrains Mono',
    fontSize: fontSize,
    height: height,
    letterSpacing: letterSpacing,
    fontWeight: fontWeight,
    color: color,
  );
}

ThemeData buildKopiKitaLightTheme() {
  final baseText = _workSansTextTheme().apply(
    bodyColor: KopiKitaColors.espressoInk,
    displayColor: KopiKitaColors.espressoInk,
  );
  const colorScheme = ColorScheme.light(
    primary: KopiKitaColors.mangoTango,
    onPrimary: KopiKitaColors.espressoInk, // 7.31:1 AAA
    secondary: KopiKitaColors.newCar,
    onSecondary: Colors.white, // 6.86:1 AA
    surface: Colors.white,
    onSurface: KopiKitaColors.espressoInk,
    onSurfaceVariant: KopiKitaColors.mutedLight,
    surfaceContainerHighest: KopiKitaColors.linenSubtle,
    error: KopiKitaColors.errorLight,
    onError: Colors.white,
    outline: KopiKitaColors.outlineLight,
  );

  return _buildTheme(
    brightness: Brightness.light,
    scaffoldBackgroundColor: KopiKitaColors.linen,
    colorScheme: colorScheme,
    baseText: baseText,
    statusColors: KopiKitaStatusColors.light,
    inputFillColor: Colors.white,
    focusBorderColor: KopiKitaColors.newCar,
    accentTextColor: KopiKitaColors.mango700,
  );
}

ThemeData buildKopiKitaDarkTheme() {
  final baseText = _workSansTextTheme(ThemeData.dark().textTheme).apply(
    bodyColor: KopiKitaColors.warmWhite,
    displayColor: KopiKitaColors.warmWhite,
  );
  const colorScheme = ColorScheme.dark(
    primary: KopiKitaColors.mangoTango,
    onPrimary: KopiKitaColors.espressoInk, // 7.31:1 AAA
    secondary: KopiKitaColors.lightCobalt,
    onSecondary: KopiKitaColors.espressoInk, // 7.56:1 AAA
    surface: KopiKitaColors.darkSurface,
    onSurface: KopiKitaColors.warmWhite,
    onSurfaceVariant: KopiKitaColors.mutedDark,
    surfaceContainerHighest: KopiKitaColors.darkSurfaceSubtle,
    error: KopiKitaColors.errorDark,
    onError: KopiKitaColors.espressoInk,
    outline: KopiKitaColors.outlineDark,
  );

  return _buildTheme(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: KopiKitaColors.darkCanvas,
    colorScheme: colorScheme,
    baseText: baseText,
    statusColors: KopiKitaStatusColors.dark,
    inputFillColor: KopiKitaColors.darkSurfaceSubtle,
    focusBorderColor: KopiKitaColors.lightCobalt,
    accentTextColor: KopiKitaColors.mangoTango,
  );
}

ThemeData _buildTheme({
  required Brightness brightness,
  required Color scaffoldBackgroundColor,
  required ColorScheme colorScheme,
  required TextTheme baseText,
  required KopiKitaStatusColors statusColors,
  required Color inputFillColor,
  required Color focusBorderColor,
  required Color accentTextColor,
}) {
  final textColor = colorScheme.onSurface;
  final mutedColor = colorScheme.onSurfaceVariant;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: scaffoldBackgroundColor,
    colorScheme: colorScheme,
    textTheme: baseText.copyWith(
      headlineSmall: _outfit(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
      titleLarge: _outfit(
        fontSize: 20,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      titleMedium: _outfit(
        fontSize: 18,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      bodyLarge: _workSans(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: textColor,
      ),
      bodyMedium: _workSans(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: textColor,
      ),
      bodySmall: _workSans(
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: mutedColor,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scaffoldBackgroundColor,
      foregroundColor: textColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: _outfit(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _workSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        minimumSize: const Size(48, 48),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _workSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: textColor,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: BorderSide(color: colorScheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _workSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accentTextColor,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        textStyle: _workSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: _workSans(fontSize: 16, color: mutedColor),
      labelStyle: _workSans(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: mutedColor,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: focusBorderColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.error, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: brightness == Brightness.dark
          ? KopiKitaColors.mangoTango.withValues(alpha: 0.18)
          : KopiKitaColors.linen,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? accentTextColor : mutedColor,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
        final selected = states.contains(WidgetState.selected);
        return _workSans(
          fontSize: 12,
          height: 1.25,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? accentTextColor : mutedColor,
        );
      }),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        ),
        side: WidgetStatePropertyAll<BorderSide>(
          BorderSide(color: colorScheme.outline),
        ),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surface;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return textColor;
        }),
        textStyle: WidgetStatePropertyAll<TextStyle>(
          _workSans(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[statusColors],
  );
}
