import 'package:flutter/material.dart';

import '../core/color_utils.dart';
import '../theme/briefing_theme.dart';
import '../theme/tokens.dart';

/// Pastilles de la palette + sélecteur libre (teinte, saturation, luminosité).
class ColorChooser extends StatefulWidget {
  const ColorChooser({super.key, required this.value, required this.onChanged, this.palette = categoryPalette});
  final Color value;
  final ValueChanged<Color> onChanged;
  final List<Color> palette;

  @override
  State<ColorChooser> createState() => _ColorChooserState();
}

class _ColorChooserState extends State<ColorChooser> {
  bool free = false;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final hsl = HSLColor.fromColor(widget.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in widget.palette)
              _Swatch(
                color: s.readable(c),
                selected: widget.value.toARGB32() == s.readable(c).toARGB32(),
                onTap: () => widget.onChanged(s.readable(c)),
              ),
            Semantics(
              button: true,
              label: 'Couleur libre',
              child: InkResponse(
                onTap: () => setState(() => free = !free),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const SweepGradient(colors: [
                      Colors.red, Colors.yellow, Colors.green, Colors.cyan,
                      Colors.blue, Colors.purple, Colors.red,
                    ]),
                    border: Border.all(color: s.ink.withValues(alpha: free ? 0.9 : 0.2), width: 2),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (free) ...[
          const SizedBox(height: 12),
          _slider('Teinte', hsl.hue / 360, (v) => widget.onChanged(hsl.withHue(v * 360).toColor())),
          _slider('Saturation', hsl.saturation, (v) => widget.onChanged(hsl.withSaturation(v).toColor())),
          _slider('Luminosité', hsl.lightness, (v) => widget.onChanged(hsl.withLightness(v).toColor())),
          Text(colorToHex(widget.value), style: TextStyle(color: s.mute)),
        ],
      ],
    );
  }

  Widget _slider(String label, double v, ValueChanged<double> f) => Row(
        children: [
          SizedBox(width: 90, child: Text(label)),
          Expanded(child: Slider(value: v.clamp(0, 1), onChanged: f, label: label)),
        ],
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Couleur ${colorToHex(color)}',
      child: InkResponse(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
                color: selected ? s.ink : Colors.transparent, width: 3),
            boxShadow: selected
                ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 12)]
                : null,
          ),
        ),
      ),
    );
  }
}
