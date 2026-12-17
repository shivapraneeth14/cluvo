import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mode-dependent surface tokens.
///
/// The redesign ("Chigzo mobile app", 2026) is a single light theme: cream
/// paper, ink type and one orange accent. There is no dark mode in the source
/// design, so both token sets carry the same values — this keeps the existing
/// `ThemeMode` plumbing compiling without pretending to offer a dark palette.
@immutable
class CluvoTokens extends ThemeExtension<CluvoTokens> {
  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color chipFill;

  const CluvoTokens({
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.chipFill,
  });

  static const CluvoTokens light = CluvoTokens(
    background: CluvoTheme.paper,
    surface: CluvoTheme.white,
    textPrimary: CluvoTheme.ink,
    textSecondary: CluvoTheme.muted,
    border: CluvoTheme.line,
    chipFill: CluvoTheme.white,
  );

  static const CluvoTokens dark = CluvoTokens(
    background: CluvoTheme.paper,
    surface: CluvoTheme.white,
    textPrimary: CluvoTheme.ink,
    textSecondary: CluvoTheme.muted,
    border: CluvoTheme.line,
    chipFill: CluvoTheme.white,
  );

  @override
  CluvoTokens copyWith({
    Color? background,
    Color? surface,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? chipFill,
  }) {
    return CluvoTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      chipFill: chipFill ?? this.chipFill,
    );
  }

  @override
  CluvoTokens lerp(ThemeExtension<CluvoTokens>? other, double t) {
    if (other is! CluvoTokens) return this;
    return CluvoTokens(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      chipFill: Color.lerp(chipFill, other.chipFill, t)!,
    );
  }
}

class CluvoTheme {
  // ---------------------------------------------------------------------------
  // Brand palette — transcribed from the design's "Foundations" page.
  // ---------------------------------------------------------------------------
  static const Color ink = Color(0xFF14121A);
  static const Color paper = Color(0xFFF6F3EE);
  static const Color white = Color(0xFFFFFFFF);

  static const Color accent = Color(0xFFFF5B2E);
  static const Color accentTint = Color(0xFFFFE7DE);
  static const Color lilac = Color(0xFFECE6FA);
  static const Color mint = Color(0xFFE3F1E9);
  static const Color plum = Color(0xFF3E2470);

  static const Color success = Color(0xFF1E8A5A);
  static const Color successTint = Color(0xFFE7F5EE);
  static const Color error = Color(0xFFD92D20);
  static const Color dangerTint = Color(0xFFFDE8E8);
  static const Color warning = Color(0xFFA35F00);
  static const Color warningTint = Color(0xFFFDF0D5);

  /// Secondary / muted type.
  static const Color muted = Color(0xFF6E6A75);

  /// Hairline used for dividers and card outlines.
  static const Color line = Color(0xFFE7E2DB);

  // Legacy names kept so the rest of the codebase keeps compiling. Each now
  // points at the redesign's equivalent.
  static const Color primary = ink;
  static const Color primaryHover = ink;
  static const Color primaryLight = Color(0xFF2A2733);
  static const Color electricViolet = accent;
  static const Color deepNavy = ink;
  static const Color nightPurple = plum;
  static const Color lavenderBackground = paper;
  static const Color milkyFill = Color(0xFFEFEAE2);
  static const Color textPrimaryColor = ink;
  static const Color textSecondaryColor = muted;
  static const Color borderLavender = line;
  static const Color lavenderAccent = accent;
  static const Color successGreen = success;

  /// Paper-thin hairline used for dividers.
  static const double hairline = 1;

  // Media / gallery surfaces.
  static const Color lavenderFill = lilac;
  static const Color viewerBackground = ink;
  static const Color mediaScrim = Color(0x66000000);

  // Event detail semantics.
  static const Color live = error;
  static const Color neutral = muted;

  // ---------------------------------------------------------------------------
  // Typography
  // ---------------------------------------------------------------------------
  static const String bodyFamily = 'Inter';
  static const String headingFamily = 'Montserrat';

  /// Text factor applied on narrow screens **only when the OS font scale is
  /// at its normal (1.0) setting**. A user who turned on Large text keeps it.
  static double widthTextFactor(double width) {
    if (width <= 320) return 0.94;
    if (width < 360) return 0.97;
    return 1.0;
  }

  /// Resolves the final [TextScaler] for the whole app.
  ///
  /// * OS scale != 1.0 -> the user's explicit size wins, capped at
  ///   [maxTextScale] (never shrunk by narrow width).
  /// * OS scale == 1.0 -> narrow screens shrink all text by [widthTextFactor].
  static TextScaler resolveTextScaler(TextScaler osScaler, double width) {
    final os = osScaler.scale(1.0);
    if ((os - 1.0).abs() > 0.001) {
      return TextScaler.linear(os.clamp(0.8, maxTextScale));
    }
    return TextScaler.linear(widthTextFactor(width));
  }

  /// Display headings are scaled globally by [resolveTextScaler], so no
  /// separate width factor is applied here (that would double-shrink them).
  static double responsiveHeadingSize(BuildContext context, double base) {
    return base;
  }

  /// Montserrat headings. Sizes are supplied per call site.
  static TextStyle heading({
    BuildContext? context,
    double fontSize = 28,
    FontWeight fontWeight = FontWeight.w700,
    Color color = ink,
    double height = 1.16,
    double letterSpacing = -0.6,
  }) {
    return TextStyle(
      fontFamily: headingFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Inter body copy — 14 on a 1.55 leading by default.
  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = ink,
    double height = 1.55,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      fontFamily: bodyFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// 12px uppercase caption with wide tracking.
  static TextStyle caption({Color color = muted}) {
    return TextStyle(
      fontFamily: bodyFamily,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: color,
      letterSpacing: 1.1,
      height: 1.3,
    );
  }

  // ---------------------------------------------------------------------------
  // Gradients (kept for compatibility; the redesign avoids gradients except
  // the hero scrim, so these resolve to the flat brand colours).
  // ---------------------------------------------------------------------------
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [paper, paper],
  );
  static const LinearGradient headlineGradient = LinearGradient(
    colors: [ink, ink],
  );
  static const LinearGradient primaryCtaGradient = LinearGradient(
    colors: [ink, ink],
  );
  static const LinearGradient freeBannerGradient = LinearGradient(
    colors: [ink, ink],
  );

  // Body surfaces: cream in both modes.
  static Color backgroundFor(Brightness brightness) => paper;
  static Color surfaceFor(Brightness brightness) => white;
  static Color textPrimaryFor(Brightness brightness) => ink;
  static Color textSecondaryFor(Brightness brightness) => muted;
  static Color borderFor(Brightness brightness) => line;
  static Color chipFillFor(Brightness brightness) => white;
  static Color primaryTextFor(Brightness brightness) => ink;

  // Spacing scale — 4 / 8 / 12 / 16 / 24.
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;

  /// Upper bound applied to the OS font scale by [CluvoApp]'s builder.
  /// Layouts are tested up to this value (and a little beyond).
  static const double maxTextScale = 1.4;

  /// Smallest comfortable hit target, per platform accessibility guidance.
  static const double minTouchTarget = 48;

  /// Effective text scale for the current subtree, clamped to [maxTextScale].
  static double textScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, maxTextScale);

  /// Actual text scale in effect, which may be below 1.0 on narrow screens at
  /// normal OS font size. Use this to size content boxes (cards, line boxes)
  /// so they shrink along with the text.
  static double effectiveTextScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1.0);

  /// Exact rendered height of [lines] lines of text with [fontSize] and line
  /// [height] under the current text scaler. Wrap a [Text] in a `SizedBox` of
  /// this height to reserve its lines so cards keep identical heights whether
  /// the content is short, long or missing.
  static double lineBoxHeight(
    BuildContext context,
    double fontSize,
    double height, {
    int lines = 1,
  }) {
    final scaledFont = MediaQuery.textScalerOf(context).scale(fontSize);
    return scaledFont * height * lines;
  }

  /// Grows a fixed design height just enough for scaled text, so boxes that
  /// use it as a *minimum* (never a hard cap) stay comfortable at large fonts.
  static double scaledMinHeight(BuildContext context, double base) {
    final s = textScale(context);
    return base + 10.0 * ((s - 1.0) / (maxTextScale - 1.0)).clamp(0.0, 1.0);
  }

  // Width breakpoints: phone < tablet (600) < wide (900) < desktop (1024).
  static const double tabletBreakpoint = 600;
  static const double wideBreakpoint = 900;
  static const double desktopBreakpoint = 1024;

  /// Number of columns for card grids given the usable content width (the
  /// width inside page padding). Phones get 2; small tablets / landscape
  /// phones 3; wide screens 4. Thresholds keep cells roughly 150–300 dp wide.
  static int gridColumns(double availableWidth) {
    if (availableWidth >= 860) return 4;
    if (availableWidth >= 540) return 3;
    return 2;
  }

  // Spacing / radius tokens — 4 / 8 / 12 / 16 / 24, radius 12 / 18 / 24.
  static const double screenPadding = 20;
  static const double sectionSpacing = 24;
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 14;
  static const double radiusXl = 18;
  static const double radiusCard = 18;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;
  static const double radiusSearch = 999;
  static const double radiusButton = 999;

  static const double buttonHeight = 52;
  static const double appBarHeight = 56;

  static ThemeData get lightTheme => _buildTheme(CluvoTokens.light);
  static ThemeData get darkTheme => _buildTheme(CluvoTokens.dark);

  static ThemeData _buildTheme(CluvoTokens tokens) {
    const scheme = ColorScheme.light(
      primary: ink,
      onPrimary: white,
      secondary: accent,
      error: error,
      surface: white,
      onSurface: ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: bodyFamily,
      scaffoldBackgroundColor: tokens.background,
      colorScheme: scheme,
      extensions: [tokens],
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        iconTheme: const IconThemeData(color: ink, size: 22),
        titleTextStyle: body(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        shape: const Border(),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: white,
        indicatorColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return body(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? accent : muted,
            height: 1.2,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? accent : muted, size: 22);
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: ink, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error, width: 1.5),
        ),
        labelStyle: body(fontSize: 13, color: muted),
        hintStyle: body(fontSize: 14, color: muted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: white,
          minimumSize: const Size(0, buttonHeight),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusPill),
          ),
          textStyle: body(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: white,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: white,
          minimumSize: const Size(0, buttonHeight),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusPill),
          ),
          textStyle: body(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: white,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: white,
          foregroundColor: ink,
          minimumSize: const Size(0, buttonHeight),
          side: const BorderSide(color: ink),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusPill),
          ),
          textStyle: body(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: body(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: accent,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: body(fontSize: 13, color: white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSheet),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
        textColor: ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
    );
  }
}

extension CluvoThemeX on BuildContext {
  CluvoTokens get _tokens =>
      Theme.of(this).extension<CluvoTokens>() ?? CluvoTokens.light;

  Color get cluvoBackground => _tokens.background;
  Color get cluvoSurface => _tokens.surface;
  Color get cluvoTextPrimary => _tokens.textPrimary;
  Color get cluvoTextSecondary => _tokens.textSecondary;
  Color get cluvoBorder => _tokens.border;
  Color get cluvoChipFill => _tokens.chipFill;
  Color get cluvoPrimaryText => CluvoTheme.ink;

  /// The single brand accent used for links, dates and active states.
  Color get cluvoAccent => CluvoTheme.accent;
  Color get cluvoAccentTint => CluvoTheme.accentTint;
  Color get cluvoLilac => CluvoTheme.lilac;
  Color get cluvoPlum => CluvoTheme.plum;
  Color get cluvoSuccess => CluvoTheme.success;
  Color get cluvoWarning => CluvoTheme.warning;

  /// Lilac fill used for icon tiles and media placeholders.
  Color get cluvoLavenderFill => CluvoTheme.lilac;

  /// Dark surface behind full-screen photo / video viewers.
  Color get cluvoViewerBackground => CluvoTheme.viewerBackground;

  Color get cluvoErrorFill => CluvoTheme.dangerTint;
  Color get cluvoErrorBorder => const Color(0xFFF7C9C5);
  Color get cluvoErrorText => CluvoTheme.error;
  Color get cluvoSuccessFill => CluvoTheme.successTint;
  Color get cluvoSuccessBorder => const Color(0xFFBFE6D2);
  Color get cluvoSuccessText => CluvoTheme.success;
  Color get cluvoWarningFill => CluvoTheme.warningTint;
  Color get cluvoWarningText => CluvoTheme.warning;
}
