import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'briefing_theme.dart';
import 'tokens.dart';

/// Carte « Briefing » : verre lumineux, verre liquide ou neumorphisme
/// selon le style actif. Reproduit les recettes de l'appli Briefing.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Metrics.pad),
    this.radius = Metrics.cardRadius,
    this.hero = false,
    this.onTap,
    this.onLongPress,
    this.tint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Carte mise en avant (halo plus fort, comme le résumé de Briefing).
  final bool hero;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Couleur de reflet (par défaut l'accent).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final look = s.look;
    final accent = tint ?? s.accent;
    final br = BorderRadius.circular(radius);
    final glass = look.glass * (hero ? 1.3 : 1.0);

    if (s.fam != null) return _familiarCard(context, s, br);

    final List<BoxShadow> shadows;
    final Gradient fill;
    final Gradient border;
    if (look.flat) {
      shadows = [
        BoxShadow(
          color: Colors.white.withValues(alpha: 0.06),
          blurRadius: 10,
          offset: const Offset(-6, -6),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.70),
          blurRadius: 12,
          offset: const Offset(5, 6),
        ),
      ];
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(s.bg, Colors.white, 0.07)!,
          Color.lerp(s.bg, Colors.white, 0.01)!,
        ],
      );
      border = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent],
      );
    } else if (!s.dark) {
      shadows = [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: accent.withValues(alpha: 0.10 * glass),
          blurRadius: Metrics.accentBlur,
        ),
      ];
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.80),
          Colors.white.withValues(alpha: 0.55),
          Color.alphaBlend(
            accent.withValues(alpha: 0.06),
            Colors.white,
          ).withValues(alpha: 0.6),
        ],
      );
      border = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.9),
          Colors.black.withValues(alpha: 0.06),
          accent.withValues(alpha: 0.35 * glass),
        ],
      );
    } else {
      shadows = [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.55),
          blurRadius: Metrics.blur,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: accent.withValues(alpha: (0.10 * glass).clamp(0, 1)),
          blurRadius: Metrics.accentBlur,
        ),
      ];
      fill = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: (0.085 * glass).clamp(0, 1)),
          Colors.white.withValues(alpha: 0.025),
          accent.withValues(alpha: (0.05 * glass).clamp(0, 1)),
        ],
      );
      border = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.04),
          accent.withValues(alpha: (0.35 * glass).clamp(0, 1)),
        ],
      );
    }

    Widget content = DecoratedBox(
      decoration: BoxDecoration(borderRadius: br, gradient: fill),
      child: CustomPaint(
        foregroundPainter: _GradientBorderPainter(border, radius),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (look.glassy && s.animate) {
      content = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: content,
      );
    }
    content = ClipRRect(borderRadius: br, child: content);
    if (onTap != null || onLongPress != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: br,
          onTap: onTap,
          onLongPress: onLongPress,
          child: content,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: br, boxShadow: shadows),
      child: content,
    );
  }
}

extension on GlassCard {
  /// Carte « Familiar » : verre dépoli (bg2 à 58 %, flou 18, saturation 1,3 ;
  /// Calm : flou 24), liseré encre 12 %, coins 22, ombre douce.
  Widget _familiarCard(
    BuildContext context,
    BriefingStyle s,
    BorderRadius br0,
  ) {
    final p = s.fam!;
    final r = radius == Metrics.cardRadius ? 22.0 : radius;
    final br = BorderRadius.circular(r);
    final calm = p == FamiliarTheme.calm.palette;
    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        color: p.bg2.withValues(alpha: p.isDark ? (hero ? 0.66 : 0.58) : 0.62),
        border: Border.all(color: p.ink.withValues(alpha: hero ? 0.16 : 0.12)),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (s.animate) {
      final sigma = calm ? 24.0 : 18.0;
      final sat = calm ? 1.8 : 1.3;
      content = BackdropFilter(
        filter: ui.ImageFilter.compose(
          outer: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          inner: ui.ColorFilter.matrix(_saturation(sat)),
        ),
        child: content,
      );
    }
    content = ClipRRect(borderRadius: br, child: content);
    if (onTap != null || onLongPress != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: br,
          onTap: onTap,
          onLongPress: onLongPress,
          child: content,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.27 : 0.10),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: content,
    );
  }
}

/// Matrice de saturation (comme `saturate()` en CSS).
List<double> _saturation(double v) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  return [
    r + (1 - r) * v,
    g - g * v,
    b - b * v,
    0,
    0,
    r - r * v,
    g + (1 - g) * v,
    b - b * v,
    0,
    0,
    r - r * v,
    g - g * v,
    b + (1 - b) * v,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

class _GradientBorderPainter extends CustomPainter {
  _GradientBorderPainter(this.gradient, this.radius);
  final Gradient gradient;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = gradient.createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_GradientBorderPainter old) =>
      old.gradient != gradient || old.radius != radius;
}

/// Fond « aurore » : 3 lueurs floues (accent + 2 plasmas) qui dérivent.
/// Immobile si les animations sont réduites ou en mode économie.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 48),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    // Familiar : fréquences 0,07 et 0,05 rad/s du dashboard ; une boucle de
    // 200π s (≈ 10 min 28) retombe pile sur ses pas, sans saut.
    final d = context.bs.isFamiliar
        ? const Duration(milliseconds: 628319)
        : const Duration(seconds: 48);
    if (_c.duration != d) {
      final was = _c.isAnimating;
      _c.duration = d;
      if (was) _c.repeat();
    }
    final animate =
        context.bs.animate && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_c.isAnimating) {
      _c.repeat();
    } else if (!animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    _sync();
    return ColoredBox(
      color: s.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (s.wallpaper != null) ...[
            Image.asset(s.wallpaper!, fit: BoxFit.cover, gaplessPlayback: true),
            ColoredBox(color: s.bg.withValues(alpha: s.veil.clamp(0.0, 1.0))),
          ] else
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) =>
                    CustomPaint(painter: _AuroraPainter(s, _c.value)),
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.s, this.t);
  final BriefingStyle s;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (s.fam != null) return _paintFamiliar(canvas, size);
    final a = s.look.aurora;
    final base = s.dark ? 0.16 : 0.22;
    final w = size.width, h = size.height;
    final phase = t * 2 * math.pi;
    final blobs = [
      (
        s.plasma1,
        Offset(
          w * (0.15 + 0.10 * math.sin(phase)),
          h * (0.08 + 0.05 * math.cos(phase)),
        ),
        w * 0.9,
      ),
      (
        s.plasma2,
        Offset(
          w * (0.95 + 0.08 * math.cos(phase * 2)),
          h * (0.35 + 0.08 * math.sin(phase)),
        ),
        w * 0.8,
      ),
      (
        s.accent,
        Offset(
          w * (0.35 + 0.12 * math.cos(phase)),
          h * (0.95 + 0.04 * math.sin(phase * 2)),
        ),
        w * 0.85,
      ),
    ];
    for (final (color, center, radius) in blobs) {
      final alpha = (base * a).clamp(0.0, 0.45);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  /// Fond animé du dashboard : 3 lueurs w1..w3 (rayon 60 % du grand côté,
  /// opacité 0,6) qui tournent lentement.
  void _paintFamiliar(Canvas canvas, Size size) {
    final p = s.fam!;
    final w = size.width, h = size.height;
    final sec = t * 200 * math.pi;
    final r = math.max(w, h) * 0.6;
    final ws = [p.w1, p.w2, p.w3];
    for (var i = 0; i < 3; i++) {
      final c = Offset(
        w * (0.5 + 0.4 * math.sin(sec * 0.07 + i * 2.1)),
        h * (0.5 + 0.4 * math.cos(sec * 0.05 + i * 1.7)),
      );
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [ws[i].withValues(alpha: 0.6), ws[i].withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawRect(Offset.zero & size, paint);
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.t != t || old.s != s;
}

/// Texte avec halo lumineux de l'accent (titres Briefing).
class GlowText extends StatelessWidget {
  const GlowText(this.text, {super.key, this.style, this.radius = 18});
  final String text;
  final TextStyle? style;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final glow = s.glow;
    final base = style ?? Theme.of(context).textTheme.headlineMedium!;
    return Text(
      text,
      style: base.copyWith(
        shadows: glow <= 0
            ? null
            : [
                Shadow(
                  color: s.accent.withValues(
                    alpha: (0.75 * glow).clamp(0, 1) * 0.6,
                  ),
                  blurRadius: radius * glow,
                ),
              ],
      ),
    );
  }
}

/// Petit titre de section en capitales espacées (« TÂCHES », « MAILS »…).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Pastille ronde colorée avec une icône (catégories, comptes).
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.label,
  });
  final IconData icon;
  final Color color;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final c = s.readable(color);
    return Semantics(
      label: label,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.withValues(alpha: s.dark ? 0.16 : 0.18),
          border: Border.all(color: c.withValues(alpha: 0.45)),
        ),
        child: Icon(icon, size: size * 0.5, color: c),
      ),
    );
  }
}
