import 'package:flutter/material.dart';

import '../core/color_utils.dart';
import 'theme_settings.dart';
import 'tokens.dart';

/// Extension de thème : tout ce que les widgets « Briefing » utilisent.
@immutable
class BriefingStyle extends ThemeExtension<BriefingStyle> {
  const BriefingStyle({
    required this.look,
    required this.accent,
    required this.plasma1,
    required this.plasma2,
    required this.bg,
    required this.ink,
    required this.mute,
    required this.danger,
    required this.ok,
    required this.animate,
    this.fam,
    this.wallpaper,
    this.veil = 0.25,
  });

  /// Thème du dashboard Familiar Perso : verre dépoli et 3 lueurs w1, w2, w3.
  /// [wallpaper] : image intégrée (asset) affichée sous un voile [veil].
  factory BriefingStyle.familiar(FamiliarPalette p,
      {bool animate = true, String? wallpaper, double veil = 0.25}) {
    final dark = p.isDark;
    final surface = composite(p.bg2.withValues(alpha: 0.58), p.bg);
    return BriefingStyle(
      // Look de même luminosité : sert aux réglages qui en dépendent.
      look: dark ? Look.nocturne : Look.porcelaine,
      accent: ensureContrast(p.acc, p.bg, minRatio: 3.0),
      plasma1: p.w1,
      plasma2: p.w2,
      bg: p.bg,
      ink: p.ink,
      mute: p.mute,
      danger: ensureContrast(
          dark ? BriefingInk.danger : BriefingInk.dangerLight, surface,
          minRatio: 3.0),
      ok: ensureContrast(dark ? BriefingInk.ok : BriefingInk.okLight, surface,
          minRatio: 3.0),
      animate: animate,
      fam: p,
      wallpaper: wallpaper,
      veil: veil,
    );
  }

  factory BriefingStyle.resolve(Look look, AccentColors c,
      {bool animate = true}) {
    final dark = look.isDark;
    final ink = dark ? BriefingInk.ink : BriefingInk.inkLight;
    var accent = c.primary;
    // En clair, l'accent doit rester lisible sur le fond.
    if (!dark) accent = ensureContrast(accent, look.bg, minRatio: 3.0);
    return BriefingStyle(
      look: look,
      accent: accent,
      plasma1: c.plasma1,
      plasma2: c.plasma2,
      bg: look.bg,
      ink: ink,
      mute: dark ? BriefingInk.mute : BriefingInk.muteLight,
      danger: dark ? BriefingInk.danger : BriefingInk.dangerLight,
      ok: dark ? BriefingInk.ok : BriefingInk.okLight,
      animate: animate,
    );
  }

  final Look look;
  final Color accent;
  final Color plasma1;
  final Color plasma2;
  final Color bg;
  final Color ink;
  final Color mute;
  final Color danger;
  final Color ok;

  /// Faux si « réduire les animations » ou mode économie.
  final bool animate;

  /// Non nul pour un thème Familiar (sinon style Briefing).
  final FamiliarPalette? fam;
  bool get isFamiliar => fam != null;

  /// Fond d'écran (asset) et opacité du voile posé dessus.
  final String? wallpaper;
  final double veil;

  /// Halo lumineux (aucun dans les thèmes Familiar).
  double get glow => fam != null ? 0 : look.glow;

  /// Police monospace (thème TTY).
  bool get mono => fam?.mono ?? false;

  bool get dark => fam?.isDark ?? look.isDark;

  /// Couleur de « reflet » (blanc en sombre, noir en clair).
  Color get sheen => dark ? Colors.white : Colors.black;

  /// Surface des cartes Familiar (bg2) ; reflet sinon.
  Color get bg2 => fam?.bg2 ?? composite(sheen.withValues(alpha: 0.06), bg);

  /// Texte posé sur l'accent (bouton principal).
  Color get onAccent {
    if (contrastRatio(accent, Colors.black) < contrastRatio(accent, Colors.white)) {
      return Colors.white;
    }
    const ink = Color(0xFF07080D);
    // Noir pur si l'encre sombre de Briefing passe sous 4,5:1 (accent Calm).
    return contrastRatio(accent, ink) >= 4.5 ? ink : Colors.black;
  }

  /// Surface « opaque » équivalente d'une carte (pour les calculs de contraste).
  Color get cardSurface => fam != null
      ? composite(fam!.bg2.withValues(alpha: 0.58), bg)
      : dark
      ? composite(Colors.white.withValues(alpha: 0.06 * look.glass), bg)
      : composite(Colors.white.withValues(alpha: 0.55), bg);

  /// Couleur lisible pour une catégorie dans un graphique.
  Color readable(Color c) => ensureContrast(c, bg, minRatio: 3.0);

  @override
  BriefingStyle copyWith({bool? animate}) => BriefingStyle(
        fam: fam,
        wallpaper: wallpaper,
        veil: veil,
        look: look,
        accent: accent,
        plasma1: plasma1,
        plasma2: plasma2,
        bg: bg,
        ink: ink,
        mute: mute,
        danger: danger,
        ok: ok,
        animate: animate ?? this.animate,
      );

  @override
  BriefingStyle lerp(BriefingStyle? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BriefingStyle(
      look: t < 0.5 ? look : other.look,
      accent: l(accent, other.accent),
      plasma1: l(plasma1, other.plasma1),
      plasma2: l(plasma2, other.plasma2),
      bg: l(bg, other.bg),
      ink: l(ink, other.ink),
      mute: l(mute, other.mute),
      danger: l(danger, other.danger),
      ok: l(ok, other.ok),
      animate: other.animate,
      fam: t < 0.5 ? fam : other.fam,
      wallpaper: t < 0.5 ? wallpaper : other.wallpaper,
      veil: other.veil,
    );
  }
}

extension BriefingContext on BuildContext {
  BriefingStyle get bs => Theme.of(this).extension<BriefingStyle>()!;
}

/// Construit le ThemeData Material 3 à partir du style Briefing.
ThemeData buildTheme(BriefingStyle s) {
  final mono = s.mono;
  final brightness = s.dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: s.accent,
    brightness: brightness,
  ).copyWith(
    primary: s.accent,
    onPrimary: s.onAccent,
    secondary: s.plasma1,
    tertiary: s.plasma2,
    surface: s.bg,
    onSurface: s.ink,
    onSurfaceVariant: s.mute,
    error: s.danger,
    outline: s.sheen.withValues(alpha: 0.18),
    outlineVariant: s.sheen.withValues(alpha: 0.08),
    surfaceContainerHighest: composite(s.sheen.withValues(alpha: 0.10), s.bg),
    surfaceContainerHigh: composite(s.sheen.withValues(alpha: 0.07), s.bg),
    surfaceContainer: composite(s.sheen.withValues(alpha: 0.05), s.bg),
    surfaceContainerLow: composite(s.sheen.withValues(alpha: 0.035), s.bg),
    surfaceContainerLowest: s.bg,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: mono ? 'monospace' : null,
  );
  final text = base.textTheme.apply(bodyColor: s.ink, displayColor: s.ink);
  final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Metrics.pill));
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: s.bg,
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge
          ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
      headlineMedium: text.headlineMedium
          ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: text.labelSmall?.copyWith(
          color: s.mute, letterSpacing: 1.4, fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: s.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    iconTheme: IconThemeData(color: s.ink),
    dividerTheme: DividerThemeData(color: s.sheen.withValues(alpha: 0.08)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: s.accent,
        foregroundColor: s.onAccent,
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: s.ink,
        shape: pill,
        side: BorderSide(color: s.sheen.withValues(alpha: 0.18)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: s.accent, shape: pill),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: s.accent,
      foregroundColor: s.onAccent,
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide(color: s.sheen.withValues(alpha: 0.12)),
      backgroundColor: s.sheen.withValues(alpha: 0.05),
      selectedColor: s.accent.withValues(alpha: 0.22),
      labelStyle: TextStyle(color: s.ink),
      checkmarkColor: s.accent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.sheen.withValues(alpha: 0.05),
      labelStyle: TextStyle(color: s.mute),
      hintStyle: TextStyle(color: s.mute),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: s.sheen.withValues(alpha: 0.12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: s.sheen.withValues(alpha: 0.12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: s.accent, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: s.accent.withValues(alpha: 0.20),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(
          color: st.contains(WidgetState.selected) ? s.accent : s.mute)),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: st.contains(WidgetState.selected) ? s.ink : s.mute)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.isFamiliar ? s.bg2 : (s.dark ? BriefingInk.panel : s.bg),
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.isFamiliar ? s.bg2 : (s.dark ? composite(BriefingInk.panel, s.bg) : s.bg),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: s.isFamiliar ? s.bg2 : (s.dark ? composite(BriefingInk.panel, s.bg) : s.ink),
      contentTextStyle: TextStyle(color: s.dark || s.isFamiliar ? s.ink : s.bg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected) ? s.onAccent : s.mute),
      trackColor: WidgetStateProperty.resolveWith((st) =>
          st.contains(WidgetState.selected)
              ? s.accent
              : s.sheen.withValues(alpha: 0.10)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: s.ink,
      unselectedLabelColor: s.mute,
      indicatorColor: s.accent,
      dividerColor: Colors.transparent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: s.accent,
      linearTrackColor: s.sheen.withValues(alpha: 0.08),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: s.ink,
      textColor: s.ink,
      subtitleTextStyle: TextStyle(color: s.mute, fontSize: 13),
    ),
    extensions: [s],
  );
}
