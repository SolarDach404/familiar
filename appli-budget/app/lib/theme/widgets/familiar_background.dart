import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../familiar_theme.dart';
import '../theme_controller.dart';
import '../tokens.dart';
import '../wallpapers.dart';

/// Fond de l'application, à placer autour de tout le contenu
/// (`MaterialApp.builder`).
///
/// Soit un fond d'écran (image en mode « cover » + voile de la couleur bg),
/// soit le fond génératif du tableau de bord : couleur bg et 3 halos w1..w3
/// qui dérivent lentement. L'animation est coupée (image fixe) en mode
/// économie ou si le système demande de réduire les animations.
class FamiliarBackground extends ConsumerWidget {
  const FamiliarBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wp = ref.watch(themeControllerProvider.select((s) => s.effectiveWallpaper));
    final veil = ref.watch(themeControllerProvider.select((s) => s.veil));
    final ext = FamiliarExt.of(context);
    final Widget back;
    if (wp != null) {
      back = _WallpaperLayer(wallpaper: wp, veil: veil / 100, bg: ext.bg);
    } else {
      final animate = !ext.eco && !MediaQuery.disableAnimationsOf(context);
      back = GlowBackground(bg: ext.bg, glows: ext.glows, glowAlpha: ext.glowAlpha, animate: animate);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: RepaintBoundary(child: back)),
        child,
      ],
    );
  }
}

class _WallpaperLayer extends ConsumerWidget {
  const _WallpaperLayer({required this.wallpaper, required this.veil, required this.bg});

  final Wallpaper wallpaper;
  final double veil;
  final Color bg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mq = MediaQuery.of(context);
    // Décodage à la taille de l'écran : économise la mémoire.
    final px = (mq.size.longestSide * mq.devicePixelRatio).round().clamp(256, 4096);
    ImageProvider? provider;
    if (wallpaper.asset != null) {
      provider = AssetImage(wallpaper.asset!);
    } else {
      final dir = ref.watch(wallpaperDirProvider).value;
      if (dir != null) provider = FileImage(File(p.join(dir, wallpaper.fileName!)));
    }
    return ColoredBox(
      color: bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (provider != null)
            Image(
              image: ResizeImage(provider, width: px, height: px, policy: ResizeImagePolicy.fit),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          // Voile : couleur bg à l'opacité choisie (`.wp::after`).
          ColoredBox(color: bg.withValues(alpha: veil.clamp(0.0, 1.0))),
        ],
      ),
    );
  }
}

/// Fond génératif : bg + 3 dégradés radiaux qui dérivent
/// (`x = W·(.5 + .4·sin(t·.07 + i·2.1))`, `y = H·(.5 + .4·cos(t·.05 + i·1.7))`,
/// `r = max(W, H)·.6`, opacité .6). 30 images/s au plus.
class GlowBackground extends StatefulWidget {
  const GlowBackground({
    super.key,
    required this.bg,
    required this.glows,
    this.glowAlpha = FamiliarTokens.glowAlpha,
    this.animate = true,
  });

  final Color bg;
  final List<Color> glows;

  /// Opacité des halos (0,6 pour Familiar, selon « aurora » pour Briefing).
  final double glowAlpha;
  final bool animate;

  @override
  State<GlowBackground> createState() => _GlowBackgroundState();
}

class _GlowBackgroundState extends State<GlowBackground> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<double> _time = ValueNotifier(0);
  Duration _lastPaint = Duration.zero;
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(GlowBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.animate && !_ticker.isActive) {
      _offset = _time.value;
      _lastPaint = Duration.zero;
      _ticker.start();
    } else if (!widget.animate && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (elapsed - _lastPaint < FamiliarTokens.backgroundFrame && elapsed != Duration.zero) return;
    _lastPaint = elapsed;
    _time.value = _offset + elapsed.inMicroseconds / 1e6;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: GlowPainter(time: _time, bg: widget.bg, glows: widget.glows, glowAlpha: widget.glowAlpha),
      child: const SizedBox.expand(),
    );
  }
}

/// Peintre du fond génératif (port du « ticker » de app.js).
class GlowPainter extends CustomPainter {
  GlowPainter({required this.time, required this.bg, required this.glows, this.glowAlpha = FamiliarTokens.glowAlpha})
    : super(repaint: time);

  final ValueListenable<double> time;
  final Color bg;
  final List<Color> glows;
  final double glowAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = time.value;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = bg);
    final r = math.max(w, h) * .6;
    for (var i = 0; i < glows.length; i++) {
      final c = glows[i];
      final x = w * (.5 + .4 * math.sin(t * .07 + i * 2.1));
      final y = h * (.5 + .4 * math.cos(t * .05 + i * 1.7));
      if (r <= 0) continue;
      final shader = RadialGradient(
        colors: [
          c.withValues(alpha: c.a * glowAlpha),
          c.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(x, y), radius: r));
      canvas.drawRect(rect, Paint()..shader = shader);
    }
  }

  @override
  bool shouldRepaint(GlowPainter oldDelegate) =>
      oldDelegate.bg != bg ||
      oldDelegate.glowAlpha != glowAlpha ||
      !listEquals(oldDelegate.glows, glows) ||
      oldDelegate.time != time;
}
