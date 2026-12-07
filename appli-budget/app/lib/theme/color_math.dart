import 'dart:ui' show Color;

/// Outils couleur portés à l'identique du tableau de bord « Familiar Perso »
/// (`src/app.js`) pour que les codes `FD-` et les thèmes générés soient
/// identiques octet pour octet.

/// Reste « à la JavaScript » : le signe suit celui du dividende
/// (`-7 % 6 === -1` en JS, alors que `-7 % 6 == 5` en Dart).
double jsMod(double a, double b) => a.remainder(b);

/// Arrondi `Math.round` de JS (demi vers +∞).
int jsRound(double x) => (x + 0.5).floorToDouble().toInt();

/// Port exact de `hsl(h, s, l)` de app.js : renvoie `#rrggbb` en minuscules.
String hsl(num h, num s, num l) {
  final hh = jsMod(jsMod(h.toDouble(), 360) + 360, 360);
  final ss = s / 100;
  final ll = l / 100;
  final q = ss * (ll < 1 - ll ? ll : 1 - ll);
  double f(int n) {
    final k = jsMod(n + hh / 30, 12);
    final inner = [k - 3, 9 - k, 1.0].reduce((a, b) => a < b ? a : b);
    return ll - q * (inner > -1 ? inner : -1);
  }

  return '#${[f(0), f(8), f(4)].map((x) => jsRound(x * 255).toRadixString(16).padLeft(2, '0')).join()}';
}

/// Port de `lum()` de app.js (luminance « perçue » 0..1, pas celle du WCAG).
/// Sert à décider si un thème perso est clair (> 0,5) ou sombre.
double perceivedLum(String hex) {
  final h = hex.substring(1);
  int c(int i) => int.parse(h.substring(i, i + 2), radix: 16);
  return (c(0) * .299 + c(2) * .587 + c(4) * .114) / 255;
}

final RegExp _hexRe = RegExp(r'^#[0-9a-f]{6}$', caseSensitive: false);

/// `true` si [s] est de la forme `#rrggbb` (casse indifférente).
bool isHex6(String s) => _hexRe.hasMatch(s);

/// `#rrggbb` → [Color] opaque.
Color colorFromHex(String hex) {
  final v = int.parse(hex.substring(1), radix: 16);
  return Color(0xFF000000 | v);
}

/// [Color] → `#rrggbb` en minuscules (alpha ignoré).
String hexFromColor(Color c) {
  String two(double v) => jsRound(v * 255).clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}';
}
