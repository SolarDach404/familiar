import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../color_math.dart';
import '../familiar_theme.dart';
import '../tokens.dart';

/// Ouvre le sélecteur de couleur (teinte / saturation / luminosité + code
/// hexadécimal). Renvoie `#rrggbb` en minuscules, ou `null` si annulé.
Future<String?> showFamiliarColorPicker(BuildContext context, {required String initial, required String title}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ColorPickerDialog(initial: initial, title: title),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial, required this.title});

  final String initial;
  final String title;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(colorFromHex(widget.initial));
  late final TextEditingController _hex = TextEditingController(text: widget.initial.toLowerCase());
  bool _hexError = false;

  String get _value => hexFromColor(_hsv.toColor());

  void _set(HSVColor c) {
    setState(() {
      _hsv = c;
      _hexError = false;
      _hex.text = _value;
    });
  }

  void _onHex(String v) {
    final t = v.trim().startsWith('#') ? v.trim() : '#${v.trim()}';
    setState(() {
      _hexError = !isHex6(t);
      if (!_hexError) _hsv = HSVColor.fromColor(colorFromHex(t.toLowerCase()));
    });
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
    final color = _hsv.toColor();
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Aperçu de la couleur $_value',
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(FamiliarTokens.radiusField),
                border: Border.all(color: ext.border, width: ext.borderWidth),
              ),
            ),
          ),
          const SizedBox(height: FamiliarTokens.space4),
          _GradientSlider(
            label: 'Teinte',
            value: _hsv.hue,
            max: 360,
            colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble() % 360, 1, 1).toColor()],
            format: (v) => '${v.round()}°',
            onChanged: (v) => _set(_hsv.withHue(v.clamp(0, 359.999))),
          ),
          _GradientSlider(
            label: 'Saturation',
            value: _hsv.saturation * 100,
            max: 100,
            colors: [_hsv.withSaturation(0).toColor(), _hsv.withSaturation(1).toColor()],
            format: (v) => '${v.round()} %',
            onChanged: (v) => _set(_hsv.withSaturation(v / 100)),
          ),
          _GradientSlider(
            label: 'Luminosité',
            value: _hsv.value * 100,
            max: 100,
            colors: [_hsv.withValue(0).toColor(), _hsv.withValue(1).toColor()],
            format: (v) => '${v.round()} %',
            onChanged: (v) => _set(_hsv.withValue(v / 100)),
          ),
          const SizedBox(height: FamiliarTokens.space2),
          TextField(
            controller: _hex,
            decoration: InputDecoration(
              labelText: 'Code hexadécimal',
              hintText: '#rrggbb',
              errorText: _hexError ? 'Format attendu : #rrggbb' : null,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
              LengthLimitingTextInputFormatter(7),
            ],
            autocorrect: false,
            onChanged: _onHex,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(
          onPressed: _hexError ? null : () => Navigator.of(context).pop(_value),
          child: const Text('Valider'),
        ),
      ],
    );
  }
}

/// Curseur dont la piste montre un dégradé (teinte, saturation…).
class _GradientSlider extends StatelessWidget {
  const _GradientSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.colors,
    required this.format,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double max;
  final List<Color> colors;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label : ${format(value)}', style: ext.money(theme.textTheme.labelMedium?.copyWith(color: ext.mute))),
        Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FamiliarTokens.space5),
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                  borderRadius: BorderRadius.circular(FamiliarTokens.radiusPill),
                  border: Border.all(color: ext.border),
                ),
              ),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: const Color(0x00000000),
                inactiveTrackColor: const Color(0x00000000),
                thumbColor: ext.ink,
              ),
              child: Slider(
                value: value.clamp(0, max),
                max: max,
                semanticFormatterCallback: (v) => '$label ${format(v)}',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
