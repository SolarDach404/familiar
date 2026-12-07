import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/color_utils.dart';
import 'briefing_theme.dart';
import 'tokens.dart';

/// Trio de couleurs d'accent (principal + 2 lueurs).
@immutable
class AccentColors {
  const AccentColors(this.primary, this.plasma1, this.plasma2);
  factory AccentColors.of(Accent a) =>
      AccentColors(a.primary, a.plasma1, a.plasma2);
  final Color primary;
  final Color plasma1;
  final Color plasma2;

  @override
  bool operator ==(Object other) =>
      other is AccentColors &&
      other.primary == primary &&
      other.plasma1 == plasma1 &&
      other.plasma2 == plasma2;
  @override
  int get hashCode => Object.hash(primary, plasma1, plasma2);
}

/// Réglages du thème, enregistrés sur le téléphone.
@immutable
class ThemeSettings {
  const ThemeSettings({
    this.look = Look.nocturne,
    this.accent = Accent.champagne,
    this.custom,
    this.followSystem = false,
    this.autoByHour = false,
    this.dayLook = Look.verre,
    this.nightLook = Look.nocturne,
    this.dayStartHour = 7,
    this.nightStartHour = 20,
    this.economy = false,
    this.familiar,
    this.familiarCustom,
    this.wallpaper,
    this.veil = 25,
  });

  /// Famille Familiar : nom d'un [FamiliarTheme], ou `perso` pour
  /// [familiarCustom]. Nul = famille Briefing.
  final String? familiar;
  final FamiliarPalette? familiarCustom;

  /// Fond d'écran des thèmes Familiar. Nul = automatique (Calm : vagues
  /// noires, comme son image intégrée dans le dashboard ; autres : aucun).
  final Wallpaper? wallpaper;

  /// Voile sur le fond d'écran, en % (curseur « voile » du dashboard).
  final int veil;

  /// Palette Familiar active, ou nulle si la famille est Briefing.
  FamiliarPalette? get familiarPalette {
    if (familiar == null) return null;
    if (familiar == 'perso') return familiarCustom;
    for (final t in FamiliarTheme.values) {
      if (t.name == familiar) return t.palette;
    }
    return null;
  }

  Wallpaper get effectiveWallpaper =>
      wallpaper ?? (familiar == FamiliarTheme.calm.name ? Wallpaper.vagues : Wallpaper.none);

  /// Nom lisible du thème actif.
  String get label {
    if (familiar == 'perso') return 'Familiar · Perso';
    for (final t in FamiliarTheme.values) {
      if (t.name == familiar) return 'Familiar · ${t.label}';
    }
    return '${look.label} · ${custom == null ? accent.label : 'Perso'}';
  }

  /// Style complet à l'instant [now] (Briefing ou Familiar).
  BriefingStyle styleAt(DateTime now, Brightness platform) {
    final fp = familiarPalette;
    if (fp != null) {
      return BriefingStyle.familiar(fp,
          animate: !economy,
          wallpaper: effectiveWallpaper.asset,
          veil: veil / 100);
    }
    return BriefingStyle.resolve(lookAt(now, platform), colors, animate: !economy);
  }

  final Look look;
  final Accent accent;

  /// Thème « Perso » : si non nul, remplace [accent].
  final AccentColors? custom;

  /// Clair/sombre selon le système (Porcelaine le jour, [look] la nuit).
  final bool followSystem;

  /// Style automatique selon l'heure.
  final bool autoByHour;
  final Look dayLook;
  final Look nightLook;
  final int dayStartHour;
  final int nightStartHour;

  /// Mode économie : pas d'animation ni de flou.
  final bool economy;

  AccentColors get colors => custom ?? AccentColors.of(accent);

  /// Style effectif à l'instant [now].
  Look lookAt(DateTime now, Brightness platform) {
    if (autoByHour) {
      final h = now.hour;
      final isDay = dayStartHour <= nightStartHour
          ? h >= dayStartHour && h < nightStartHour
          : h >= dayStartHour || h < nightStartHour;
      return isDay ? dayLook : nightLook;
    }
    if (followSystem) {
      return platform == Brightness.light
          ? Look.porcelaine
          : (look.isDark ? look : Look.nocturne);
    }
    return look;
  }

  ThemeSettings copyWith({
    Look? look,
    Accent? accent,
    AccentColors? custom,
    bool clearCustom = false,
    bool? followSystem,
    bool? autoByHour,
    Look? dayLook,
    Look? nightLook,
    int? dayStartHour,
    int? nightStartHour,
    bool? economy,
    String? familiar,
    bool briefing = false,
    FamiliarPalette? familiarCustom,
    Wallpaper? wallpaper,
    int? veil,
  }) =>
      ThemeSettings(
        look: look ?? this.look,
        accent: accent ?? this.accent,
        custom: clearCustom ? null : (custom ?? this.custom),
        followSystem: followSystem ?? this.followSystem,
        autoByHour: autoByHour ?? this.autoByHour,
        dayLook: dayLook ?? this.dayLook,
        nightLook: nightLook ?? this.nightLook,
        dayStartHour: dayStartHour ?? this.dayStartHour,
        nightStartHour: nightStartHour ?? this.nightStartHour,
        economy: economy ?? this.economy,
        familiar: briefing ? null : (familiar ?? this.familiar),
        familiarCustom: familiarCustom ?? this.familiarCustom,
        wallpaper: wallpaper ?? this.wallpaper,
        veil: veil ?? this.veil,
      );

  /// Thème suivant : accent suivant ; après le dernier, style suivant.
  ThemeSettings next() {
    if (familiar != null) {
      final i = FamiliarTheme.values.indexWhere((t) => t.name == familiar);
      return copyWith(
          familiar: FamiliarTheme.values[(i + 1) % FamiliarTheme.values.length].name);
    }
    final ai = (accent.index + 1) % Accent.values.length;
    final li = ai == 0 ? (look.index + 1) % Look.values.length : look.index;
    return copyWith(
        accent: Accent.values[ai], look: Look.values[li], clearCustom: true);
  }

  Map<String, Object?> toJson() => {
        'look': look.name,
        'accent': accent.name,
        if (custom != null)
          'custom': [
            colorToHex(custom!.primary),
            colorToHex(custom!.plasma1),
            colorToHex(custom!.plasma2),
          ],
        'followSystem': followSystem,
        'autoByHour': autoByHour,
        'dayLook': dayLook.name,
        'nightLook': nightLook.name,
        'dayStartHour': dayStartHour,
        'nightStartHour': nightStartHour,
        'economy': economy,
        if (familiar != null) 'familiar': familiar,
        if (familiarCustom != null)
          'familiarCustom': [
            for (final c in familiarCustom!.colors) colorToHex(c),
          ],
        if (wallpaper != null) 'wallpaper': wallpaper!.name,
        'veil': veil,
      };

  factory ThemeSettings.fromJson(Map<String, Object?> j) {
    T byName<T extends Enum>(List<T> values, Object? n, T fallback) =>
        values.firstWhere((v) => v.name == n, orElse: () => fallback);
    AccentColors? custom;
    final c = j['custom'];
    if (c is List && c.length == 3) {
      final cols = c.map((e) => hexToColor('$e')).toList();
      if (cols.every((e) => e != null)) {
        custom = AccentColors(cols[0]!, cols[1]!, cols[2]!);
      }
    }
    return ThemeSettings(
      look: byName(Look.values, j['look'], Look.nocturne),
      accent: byName(Accent.values, j['accent'], Accent.champagne),
      custom: custom,
      followSystem: j['followSystem'] == true,
      autoByHour: j['autoByHour'] == true,
      dayLook: byName(Look.values, j['dayLook'], Look.verre),
      nightLook: byName(Look.values, j['nightLook'], Look.nocturne),
      dayStartHour: (j['dayStartHour'] as num?)?.toInt() ?? 7,
      nightStartHour: (j['nightStartHour'] as num?)?.toInt() ?? 20,
      economy: j['economy'] == true,
      familiar: j['familiar'] is String ? j['familiar'] as String : null,
      familiarCustom: _palette(j['familiarCustom']),
      wallpaper: j['wallpaper'] == null
          ? null
          : byName(Wallpaper.values, j['wallpaper'], Wallpaper.none),
      veil: ((j['veil'] as num?)?.toInt() ?? 25).clamp(0, 90),
    );
  }

  static FamiliarPalette? _palette(Object? v) {
    if (v is! List || v.length != 8) return null;
    final cols = v.map((e) => hexToColor('$e')).toList();
    if (cols.any((c) => c == null)) return null;
    return FamiliarPalette.fromList(cols.cast<Color>());
  }

  @override
  bool operator ==(Object other) =>
      other is ThemeSettings && jsonEncode(toJson()) == jsonEncode(other.toJson());
  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Code de thème partageable : `BR-` + base64url(JSON {look, p, a, b}).
abstract final class ThemeCode {
  static const prefix = 'BR-';

  static String encode(Look look, AccentColors c) {
    final json = jsonEncode({
      'look': look.name,
      'p': colorToHex(c.primary),
      'a': colorToHex(c.plasma1),
      'b': colorToHex(c.plasma2),
    });
    return prefix + base64Url.encode(utf8.encode(json));
  }

  /// Renvoie null si le code est invalide.
  static (Look, AccentColors)? decode(String code) {
    final t = code.trim();
    if (!t.startsWith(prefix)) return null;
    try {
      final raw = base64Url.normalize(t.substring(prefix.length));
      final m = jsonDecode(utf8.decode(base64Url.decode(raw)));
      if (m is! Map) return null;
      final look = Look.values.firstWhere((l) => l.name == m['look'],
          orElse: () => Look.nocturne);
      final p = hexToColor('${m['p']}'),
          a = hexToColor('${m['a']}'),
          b = hexToColor('${m['b']}');
      if (p == null || a == null || b == null) return null;
      return (look, AccentColors(p, a, b));
    } on FormatException {
      return null;
    }
  }
}

/// « Surprends-moi » : une teinte au hasard, puis deux lueurs en harmonie
/// (triade décalée de ±110° à ±150°), saturées et lumineuses comme Briefing.
AccentColors surprise([math.Random? rng]) {
  final r = rng ?? math.Random();
  final h = r.nextDouble() * 360;
  Color hsl(double hue, double s, double l) =>
      HSLColor.fromAHSL(1, hue % 360, s, l).toColor();
  final d1 = 110 + r.nextDouble() * 40;
  final d2 = -(110 + r.nextDouble() * 40);
  return AccentColors(
    hsl(h, 0.75 + r.nextDouble() * 0.2, 0.68 + r.nextDouble() * 0.1),
    hsl(h + d1, 0.85, 0.62),
    hsl(h + d2, 0.85, 0.62),
  );
}

/// Code de thème du dashboard Familiar Perso : `FD-` + base64 (btoa) du JSON
/// des 8 couleurs, dans l'ordre bg, bg2, ink, mute, acc, w1, w2, w3.
/// Même format que `shareTheme()` / `importTheme()` de familiar-perso/src/app.js :
/// un code copié dans l'un se colle dans l'autre.
abstract final class FamiliarCode {
  static const prefix = 'FD-';

  static String encode(FamiliarPalette p) => prefix +
      base64.encode(utf8.encode(
          jsonEncode([for (final c in p.colors) colorToHex(c).toLowerCase()])));

  /// Renvoie null si le code est invalide.
  static FamiliarPalette? decode(String code) {
    var t = code.trim();
    if (t.startsWith(prefix)) t = t.substring(prefix.length);
    try {
      final v = jsonDecode(utf8.decode(base64.decode(base64.normalize(t))));
      if (v is! List || v.length != 8) return null;
      final hex = RegExp(r'^#[0-9a-fA-F]{6}$');
      if (!v.every((x) => x is String && hex.hasMatch(x))) return null;
      return FamiliarPalette.fromList([for (final x in v) hexToColor(x as String)!]);
    } on FormatException {
      return null;
    }
  }
}

/// `hsl()` de app.js (teinte en degrés, saturation et luminosité en %),
/// arrondi à l'octet comme le dashboard.
Color jsHsl(num h, num s, num l) {
  final hh = ((h % 360) + 360) % 360;
  final ss = s / 100, ll = l / 100;
  final q = ss * math.min(ll, 1 - ll);
  double f(int n) {
    final k = (n + hh / 30) % 12;
    return ll - q * math.max(-1, math.min(math.min(k - 3, 9 - k), 1));
  }
  int b(double x) => (x * 255).round().clamp(0, 255);
  return Color.fromARGB(255, b(f(0)), b(f(8)), b(f(4)));
}

/// « Surprise me » : même algorithme que `surprise()` du dashboard.
FamiliarPalette familiarSurprise([math.Random? rng]) {
  final r = rng ?? math.Random();
  final h = r.nextDouble() * 360, d = h + 40 + r.nextDouble() * 120;
  return FamiliarPalette.fromList([
    jsHsl(h, 40, 7), jsHsl(h, 35, 13), jsHsl(h, 30, 93), jsHsl(h, 15, 62),
    jsHsl(d, 85, 62), jsHsl(h, 60, 25), jsHsl(d, 55, 22), jsHsl(h + 80, 50, 20),
  ]);
}

/// « Couleurs du fond » : deux teintes dominantes h1, h2 (comme
/// `themeFromWallpaper()` du dashboard), puis la même recette de couleurs.
FamiliarPalette familiarFromHues(double h1, double h2) => FamiliarPalette.fromList([
      jsHsl(h1, 40, 7), jsHsl(h1, 35, 13), jsHsl(h1, 25, 94), jsHsl(h1, 12, 62),
      jsHsl(h2, 80, 62), jsHsl(h1, 60, 25), jsHsl(h2, 55, 22), jsHsl(h1 + 70, 50, 20),
    ]);
