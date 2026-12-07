import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../briefing.dart';
import '../familiar_theme.dart';
import '../tokens.dart';

/// Matrice CSS `saturate(s)` (Filter Effects, feColorMatrix « saturate »).
List<double> saturationMatrix(double s) => [
  0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, //
  0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0, //
  0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// Carte en verre dépoli (`.w` du tableau de bord) : fond `--glass`,
/// `backdrop-filter: blur() saturate()`, bordure ink 12 %, rayon 22,
/// ombre `0 10px 30px #0004`. En mode économie : pas de flou.
///
/// Thème Briefing : recette des cartes de l'appli Briefing (remplissage en
/// dégradé blanc → accent, liseré dégradé de 1 dp, halo coloré, rayon 24 ;
/// ombres douces sans liseré en Neumorphisme).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = FamiliarTokens.cardPadding,
    this.radius,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Rayon ; par défaut celui du thème (22, ou 24 en Briefing).
  final double? radius;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
    final radius = this.radius ?? ext.cardRadius;
    final br = BorderRadius.circular(radius);
    // Material transparent : les ListTile/InkWell peignent au-dessus du verre.
    final inner = Material(
      type: MaterialType.transparency,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: br,
              child: Padding(padding: padding, child: child),
            ),
    );
    final b = ext.briefing;
    if (b != null) return _briefing(context, ext, b, br, radius, inner);
    // Bordure peinte au premier plan, par-dessus le verre.
    final content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: ext.border, width: ext.borderWidth),
      ),
      position: DecorationPosition.foreground,
      child: ColoredBox(color: ext.glass, child: inner),
    );
    Widget clipped = ClipRRect(borderRadius: br, child: content);
    if (!ext.eco && ext.glassBlur > 0) {
      clipped = ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ui.ImageFilter.compose(
            outer: ColorFilter.matrix(saturationMatrix(ext.glassSaturation)),
            inner: ui.ImageFilter.blur(sigmaX: ext.glassBlur, sigmaY: ext.glassBlur, tileMode: TileMode.mirror),
          ),
          child: content,
        ),
      );
    }
    return Semantics(
      container: true,
      label: semanticLabel,
      child: CustomPaint(
        painter: _OuterShadowPainter(radius: radius, shadows: FamiliarTokens.cardShadow),
        child: clipped,
      ),
    );
  }

  Widget _briefing(
    BuildContext context,
    FamiliarExt ext,
    BriefingStyle b,
    BorderRadius br,
    double radius,
    Widget inner,
  ) {
    const white = Color(0xFFFFFFFF), black = Color(0xFF000000);
    final look = b.look;
    final g = look.glass;
    final acc = ext.acc;
    Color w(double a) => white.withValues(alpha: a.clamp(0.0, 1.0));
    final List<BoxShadow> shadows;
    final Gradient fill;
    Gradient? border;
    if (look.flat) {
      // Neumorphisme : lumière en haut à gauche, ombre en bas à droite, pas de liseré.
      shadows = [
        BoxShadow(color: w(.06), offset: const Offset(-6, -6), blurRadius: 10),
        BoxShadow(color: black.withValues(alpha: .7), offset: const Offset(5, 6), blurRadius: 12),
      ];
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.alphaBlend(w(.035), ext.bg), ext.bg],
      );
    } else if (ext.isLight) {
      // Porcelaine (ajout) : verre blanc sur fond clair.
      shadows = [
        BoxShadow(color: black.withValues(alpha: .08), offset: const Offset(0, 8), blurRadius: 26),
        BoxShadow(color: acc.withValues(alpha: .10 * g), blurRadius: 36),
      ];
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .6, 1],
        colors: [
          w(.92),
          w(.72),
          Color.alphaBlend(acc.withValues(alpha: .06 * g), w(.72)),
        ],
      );
      border = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          w(1),
          ext.ink.withValues(alpha: .06),
          acc.withValues(alpha: .35 * g),
        ],
      );
    } else {
      shadows = [
        BoxShadow(color: black.withValues(alpha: .55), offset: const Offset(0, 10), blurRadius: 26),
        BoxShadow(color: acc.withValues(alpha: .10 * g), blurRadius: 36),
      ];
      // Fond sombre léger sous le verre : le texte reste lisible même sur l'aurora la plus forte.
      final base = ext.bg.withValues(alpha: .45);
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .55, 1],
        colors: [
          Color.alphaBlend(w(.085 * g), base),
          Color.alphaBlend(w(.025), base),
          Color.alphaBlend(acc.withValues(alpha: .05 * g), base),
        ],
      );
      border = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .5, 1],
        colors: [
          w(.30),
          w(.04),
          acc.withValues(alpha: (.35 * g).clamp(0.0, 1.0)),
        ],
      );
    }
    Widget body = DecoratedBox(
      decoration: BoxDecoration(gradient: fill),
      child: inner,
    );
    if (border != null) {
      body = CustomPaint(
        foregroundPainter: _GradientBorderPainter(radius: radius, gradient: border),
        child: body,
      );
    }
    Widget card = ClipRRect(borderRadius: br, child: body);
    if (!ext.eco && !look.flat && ext.glassBlur > 0) {
      card = ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ui.ImageFilter.compose(
            outer: ColorFilter.matrix(saturationMatrix(ext.glassSaturation)),
            inner: ui.ImageFilter.blur(sigmaX: ext.glassBlur, sigmaY: ext.glassBlur, tileMode: TileMode.mirror),
          ),
          child: body,
        ),
      );
    }
    return Semantics(
      container: true,
      label: semanticLabel,
      child: CustomPaint(
        painter: _OuterShadowPainter(radius: radius, shadows: shadows),
        child: card,
      ),
    );
  }
}

/// Liseré de 1 dp en dégradé (cartes Briefing).
class _GradientBorderPainter extends CustomPainter {
  const _GradientBorderPainter({required this.radius, required this.gradient});

  final double radius;
  final Gradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(.5), Radius.circular(radius - .5));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = gradient.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GradientBorderPainter old) => old.radius != radius || old.gradient != gradient;
}

/// Ombre portée peinte uniquement à l'extérieur de la carte (comme
/// `box-shadow` en CSS), pour ne pas assombrir le verre translucide.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({required this.radius, required this.shadows});

  final double radius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.save();
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(rrect);
    canvas.clipPath(outside);
    for (final s in shadows) {
      final paint = Paint()
        ..color = s.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma);
      canvas.drawRRect(rrect.shift(s.offset).inflate(s.spreadRadius), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter oldDelegate) =>
      oldDelegate.radius != radius || !listEquals(oldDelegate.shadows, shadows);
}
