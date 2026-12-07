import 'dart:ui' as ui show FontFeature, lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'briefing.dart';
import 'contrast.dart';
import 'palette.dart';
import 'tokens.dart';

/// Extension de thème propre à Familiar : verre, halos, police, montants.
@immutable
class FamiliarExt extends ThemeExtension<FamiliarExt> {
  const FamiliarExt({
    required this.paletteId,
    required this.isLight,
    required this.bg,
    required this.bg2,
    required this.ink,
    required this.mute,
    required this.acc,
    required this.glass,
    required this.glassBlur,
    required this.glassSaturation,
    required this.border,
    required this.borderWidth,
    required this.w1,
    required this.w2,
    required this.w3,
    required this.positive,
    required this.negative,
    required this.mono,
    required this.eco,
    this.briefing,
  });

  factory FamiliarExt.fromPalette(FamiliarPalette p, {bool eco = false}) => FamiliarExt(
    paletteId: p.id,
    isLight: p.isLight,
    bg: p.bg,
    bg2: p.bg2,
    ink: p.ink,
    mute: p.mute,
    acc: p.acc,
    glass: p.glass,
    glassBlur: p.glassBlur,
    glassSaturation: p.glassSaturation,
    border: p.cardBorderColor ?? p.ink.withValues(alpha: FamiliarTokens.borderAlpha),
    borderWidth: p.cardBorderWidth,
    w1: p.w1,
    w2: p.w2,
    w3: p.w3,
    positive: readableOn(p.briefing != null ? BriefingInk.ok : _green, p.bg2, min: 4.5, also: [p.bg]),
    negative: readableOn(p.briefing != null ? BriefingInk.danger : _red, p.bg2, min: 4.5, also: [p.bg]),
    mono: p.mono,
    eco: eco,
    briefing: p.briefing,
  );

  // Teintes de base des montants (ajustées au thème par readableOn).
  static const Color _green = Color(0xFF2FB36B);
  static const Color _red = Color(0xFFE5484D);

  final String paletteId;
  final bool isLight;
  final Color bg, bg2, ink, mute, acc;

  /// Couleur du verre des cartes.
  final Color glass;

  /// Flou (sigma) et saturation du verre.
  final double glassBlur, glassSaturation;

  /// Bordure des cartes (ink à 12 %, blanc 2 px pour Contraste).
  final Color border;
  final double borderWidth;

  /// Halos du fond animé.
  final Color w1, w2, w3;

  /// Couleurs des montants positifs / négatifs (contraste ≥ 4,5).
  final Color positive, negative;

  /// Police à chasse fixe (TTY).
  final bool mono;

  /// Mode économie : pas de flou ni d'animation.
  final bool eco;

  /// Thème Briefing (cartes en verre à liseré dégradé, fond aurora,
  /// titres lumineux), ou `null` pour un thème Familiar.
  final BriefingStyle? briefing;

  List<Color> get glows => [w1, w2, w3];

  /// Rayon des cartes : 24 en Briefing, 22 sinon.
  double get cardRadius => briefing != null ? BriefingStyle.cardRadius : FamiliarTokens.radiusCard;

  /// Opacité des halos du fond : selon la force « aurora » en Briefing.
  double get glowAlpha => briefing == null ? FamiliarTokens.glowAlpha : (.38 * briefing!.look.aurora).clamp(0.0, .9);

  /// Style à chiffres tabulaires pour les montants (colonnes alignées).
  TextStyle money([TextStyle? style]) =>
      (style ?? const TextStyle()).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);

  /// Lit l'extension du thème courant.
  static FamiliarExt of(BuildContext context) => Theme.of(context).extension<FamiliarExt>()!;

  @override
  FamiliarExt copyWith({bool? eco}) => FamiliarExt(
    paletteId: paletteId,
    isLight: isLight,
    bg: bg,
    bg2: bg2,
    ink: ink,
    mute: mute,
    acc: acc,
    glass: glass,
    glassBlur: glassBlur,
    glassSaturation: glassSaturation,
    border: border,
    borderWidth: borderWidth,
    w1: w1,
    w2: w2,
    w3: w3,
    positive: positive,
    negative: negative,
    mono: mono,
    eco: eco ?? this.eco,
    briefing: briefing,
  );

  @override
  FamiliarExt lerp(FamiliarExt? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    double d(double a, double b) => ui.lerpDouble(a, b, t)!;
    final o = t < .5 ? this : other;
    return FamiliarExt(
      paletteId: o.paletteId,
      isLight: o.isLight,
      bg: c(bg, other.bg),
      bg2: c(bg2, other.bg2),
      ink: c(ink, other.ink),
      mute: c(mute, other.mute),
      acc: c(acc, other.acc),
      glass: c(glass, other.glass),
      glassBlur: d(glassBlur, other.glassBlur),
      glassSaturation: d(glassSaturation, other.glassSaturation),
      border: c(border, other.border),
      borderWidth: d(borderWidth, other.borderWidth),
      w1: c(w1, other.w1),
      w2: c(w2, other.w2),
      w3: c(w3, other.w3),
      positive: c(positive, other.positive),
      negative: c(negative, other.negative),
      mono: o.mono,
      eco: o.eco,
      briefing: o.briefing,
    );
  }
}

/// Raccourci : `context.familiar`.
extension FamiliarContext on BuildContext {
  FamiliarExt get familiar => FamiliarExt.of(this);
}

/// Couleur lisible sur [c] : bg ou ink du thème, la plus contrastée.
Color _onColor(Color c, FamiliarPalette p) => contrastRatio(p.bg, c) >= contrastRatio(p.ink, c) ? p.bg : p.ink;

/// Construit le [ThemeData] Material 3 d'une palette.
ThemeData buildFamiliarTheme(FamiliarPalette p, {bool eco = false}) {
  final ext = FamiliarExt.fromPalette(p, eco: eco);
  Color ink(double a) => p.ink.withValues(alpha: a);
  Color over(double a, Color base) => Color.alphaBlend(p.ink.withValues(alpha: a), base);
  final onAcc = _onColor(p.acc, p);
  final accText = readableOn(p.acc, p.bg2, min: 4.5, also: [p.bg]);
  final error = readableOn(FamiliarExt._red, p.bg2, min: 4.5, also: [p.bg]);
  final accSoft = Color.alphaBlend(p.acc.withValues(alpha: .22), p.bg2);
  final border = ext.border;
  final borderSide = BorderSide(color: border, width: ext.borderWidth);

  final scheme = ColorScheme(
    brightness: p.isLight ? Brightness.light : Brightness.dark,
    primary: p.acc,
    onPrimary: onAcc,
    primaryContainer: accSoft,
    onPrimaryContainer: p.ink,
    secondary: accText,
    onSecondary: _onColor(accText, p),
    secondaryContainer: over(.10, p.bg2),
    onSecondaryContainer: p.ink,
    tertiary: readableOn(p.w2, p.bg2, min: 3, also: [p.bg]),
    onTertiary: _onColor(readableOn(p.w2, p.bg2, min: 3, also: [p.bg]), p),
    error: error,
    onError: _onColor(error, p),
    errorContainer: Color.alphaBlend(error.withValues(alpha: .2), p.bg2),
    onErrorContainer: p.ink,
    surface: p.bg2,
    onSurface: p.ink,
    onSurfaceVariant: p.mute,
    surfaceDim: p.bg,
    surfaceBright: over(.08, p.bg2),
    surfaceContainerLowest: p.bg,
    surfaceContainerLow: Color.alphaBlend(p.bg2.withValues(alpha: .6), p.bg),
    surfaceContainer: p.bg2,
    surfaceContainerHigh: over(.05, p.bg2),
    surfaceContainerHighest: over(.10, p.bg2),
    outline: p.mute,
    outlineVariant: over(.12, p.bg2),
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    inverseSurface: p.ink,
    onInverseSurface: p.bg,
    inversePrimary: p.acc,
    surfaceTint: const Color(0x00000000),
  );

  const pill = StadiumBorder();
  final fieldRadius = BorderRadius.circular(FamiliarTokens.radiusField);
  final cardShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(ext.cardRadius), side: borderSide);
  final mono = p.mono;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: scheme.brightness,
    fontFamily: mono ? FamiliarTokens.monoFamily : FamiliarTokens.textFamily,
    fontFamilyFallback: mono ? FamiliarTokens.monoFallback : null,
  );
  var text = base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink);
  // Briefing : titres lumineux (ombre de texte couleur accent, opacité .75 × halo).
  final halo = p.briefing?.look.halo ?? 0;
  if (halo > 0) {
    final glow = [Shadow(color: p.acc.withValues(alpha: (.75 * halo).clamp(0.0, 1.0) * .6), blurRadius: 18)];
    TextStyle? g(TextStyle? s) => s?.copyWith(shadows: glow);
    text = text.copyWith(
      displayLarge: g(text.displayLarge),
      displayMedium: g(text.displayMedium),
      displaySmall: g(text.displaySmall),
      headlineLarge: g(text.headlineLarge),
      headlineMedium: g(text.headlineMedium),
      headlineSmall: g(text.headlineSmall),
      titleLarge: g(text.titleLarge),
    );
  }

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: const Color(0x00000000),
    canvasColor: p.bg2,
    dividerColor: border,
    iconTheme: IconThemeData(color: p.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: const Color(0x00000000),
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: const Color(0x00000000),
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(color: p.glass, elevation: 0, shape: cardShape, margin: EdgeInsets.zero),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: FamiliarTokens.space4),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(backgroundColor: p.acc, foregroundColor: onAcc, shape: pill),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(backgroundColor: p.bg2, foregroundColor: p.ink, shape: pill, elevation: 0),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        side: BorderSide(color: ink(.3)),
        shape: pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accText, shape: pill),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: p.ink)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.acc,
      foregroundColor: onAcc,
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: borderSide,
      backgroundColor: p.glass,
      selectedColor: accSoft,
      checkmarkColor: p.ink,
      labelStyle: text.labelLarge?.copyWith(color: p.ink),
      secondaryLabelStyle: text.labelLarge?.copyWith(color: p.ink),
      padding: const EdgeInsets.symmetric(horizontal: FamiliarTokens.space2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ink(.06),
      labelStyle: TextStyle(color: p.mute),
      hintStyle: TextStyle(color: p.mute),
      border: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: p.acc, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: error, width: 2),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.acc,
      inactiveTrackColor: ink(.16),
      thumbColor: p.acc,
      overlayColor: p.acc.withValues(alpha: .16),
      valueIndicatorColor: p.ink,
      valueIndicatorTextStyle: TextStyle(color: p.bg),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? onAcc : p.mute),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.acc : ink(.10)),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.acc : p.mute),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.acc : const Color(0x00000000),
      ),
      checkColor: WidgetStatePropertyAll(onAcc),
      side: BorderSide(color: p.mute, width: 2),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.acc : p.mute),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.acc,
      linearTrackColor: ink(.12),
      circularTrackColor: ink(.12),
      borderRadius: BorderRadius.circular(FamiliarTokens.radiusPill),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.mute,
      textColor: p.ink,
      shape: RoundedRectangleBorder(borderRadius: fieldRadius),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.bg2,
      surfaceTintColor: const Color(0x00000000),
      shape: cardShape,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.bg2,
      surfaceTintColor: const Color(0x00000000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(ext.cardRadius))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: p.bg),
      actionTextColor: readableOn(p.acc, p.ink, min: 3),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: fieldRadius),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(FamiliarTokens.space2)),
      textStyle: text.bodySmall?.copyWith(color: p.bg),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.glass,
      indicatorColor: accSoft,
      surfaceTintColor: const Color(0x00000000),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.bg2,
      shape: RoundedRectangleBorder(borderRadius: fieldRadius, side: borderSide),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: accSoft,
        selectedForegroundColor: p.ink,
        foregroundColor: p.ink,
        side: BorderSide(color: border),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.acc,
      selectionColor: p.acc.withValues(alpha: .35),
      selectionHandleColor: p.acc,
    ),
    extensions: [ext],
  );
}
