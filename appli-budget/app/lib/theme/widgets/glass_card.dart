import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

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
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = FamiliarTokens.cardPadding,
    this.radius = FamiliarTokens.radiusCard,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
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
        painter: _OuterShadowPainter(radius: radius),
        child: clipped,
      ),
    );
  }
}

/// Ombre portée peinte uniquement à l'extérieur de la carte (comme
/// `box-shadow` en CSS), pour ne pas assombrir le verre translucide.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.save();
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(rrect);
    canvas.clipPath(outside);
    for (final s in FamiliarTokens.cardShadow) {
      final paint = Paint()
        ..color = s.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma);
      canvas.drawRRect(rrect.shift(s.offset).inflate(s.spreadRadius), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter oldDelegate) => oldDelegate.radius != radius;
}
