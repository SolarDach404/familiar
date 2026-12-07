import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/color_utils.dart';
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
  });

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
      );

  /// Thème suivant : accent suivant ; après le dernier, style suivant.
  ThemeSettings next() {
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
    );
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
