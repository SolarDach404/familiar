import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';

/// « Galerie du thème » : tous les composants dans le thème courant.
class ThemeGalleryScreen extends ConsumerStatefulWidget {
  const ThemeGalleryScreen({super.key});

  @override
  ConsumerState<ThemeGalleryScreen> createState() => _ThemeGalleryScreenState();
}

class _ThemeGalleryScreenState extends ConsumerState<ThemeGalleryScreen> {
  bool _switch = true;
  bool _check = true;
  double _slider = .4;
  final Set<String> _chips = {'Courses'};

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(familiarPaletteProvider);
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final ext = FamiliarExt.of(context);
    const gap = SizedBox(height: FamiliarTokens.space4);
    const small = SizedBox(height: FamiliarTokens.space2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Galerie du thème'),
        actions: [
          IconButton(
            tooltip: 'Thème suivant',
            icon: const Icon(Icons.palette_outlined),
            onPressed: ref.read(themeControllerProvider.notifier).nextTheme,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(FamiliarTokens.space4),
          children: [
            _Card(
              title: 'Texte — ${palette.label}',
              children: [
                Text('Titre très grand', style: t.headlineMedium),
                Text('Titre de section', style: t.titleLarge),
                Text('Sous-titre', style: t.titleMedium),
                Text('Corps de texte : votre budget du mois est à jour.', style: t.bodyLarge),
                Text('Texte secondaire, plus discret.', style: t.bodyMedium?.copyWith(color: ext.mute)),
                Text('ÉTIQUETTE', style: t.labelSmall?.copyWith(color: ext.mute, letterSpacing: 1)),
              ],
            ),
            gap,
            _Card(
              title: 'Boutons',
              children: [
                Wrap(
                  spacing: FamiliarTokens.space2,
                  runSpacing: FamiliarTokens.space2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(onPressed: () {}, child: const Text('Valider')),
                    OutlinedButton(onPressed: () {}, child: const Text('Annuler')),
                    TextButton(onPressed: () {}, child: const Text('En savoir plus')),
                    FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Ajouter')),
                    const FilledButton(onPressed: null, child: Text('Désactivé')),
                    IconButton(tooltip: 'Favori', onPressed: () {}, icon: const Icon(Icons.star_outline)),
                  ],
                ),
              ],
            ),
            gap,
            _Card(
              title: 'Puces',
              children: [
                Wrap(
                  spacing: FamiliarTokens.space2,
                  runSpacing: FamiliarTokens.space2,
                  children: [
                    for (final c in const ['Courses', 'Loyer', 'Loisirs', 'Santé'])
                      FilterChip(
                        label: Text(c),
                        selected: _chips.contains(c),
                        onSelected: (v) => setState(() => v ? _chips.add(c) : _chips.remove(c)),
                      ),
                    ActionChip(avatar: const Icon(Icons.filter_list), label: const Text('Filtrer'), onPressed: () {}),
                  ],
                ),
              ],
            ),
            gap,
            _Card(
              title: 'Contrôles',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Interrupteur'),
                  value: _switch,
                  onChanged: (v) => setState(() => _switch = v),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Case à cocher'),
                  value: _check,
                  onChanged: (v) => setState(() => _check = v ?? false),
                ),
                Slider(
                  value: _slider,
                  label: '${(_slider * 100).round()} %',
                  divisions: 20,
                  semanticFormatterCallback: (v) => 'Curseur ${(v * 100).round()} %',
                  onChanged: (v) => setState(() => _slider = v),
                ),
                small,
                const TextField(
                  decoration: InputDecoration(labelText: 'Libellé', hintText: 'Ex. : courses du samedi'),
                ),
              ],
            ),
            gap,
            GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined),
                    title: const Text('Supermarché'),
                    subtitle: const Text('Hier · Carte'),
                    trailing: Text('−42,90 €', style: ext.money(t.titleMedium?.copyWith(color: ext.negative))),
                  ),
                  Divider(height: 1, color: ext.border),
                  ListTile(
                    leading: const Icon(Icons.work_outline),
                    title: const Text('Salaire'),
                    subtitle: const Text('1er du mois · Virement'),
                    trailing: Text('+2 150,00 €', style: ext.money(t.titleMedium?.copyWith(color: ext.positive))),
                  ),
                ],
              ),
            ),
            gap,
            _Card(
              title: 'Montants (chiffres tabulaires)',
              children: [
                for (final (label, amount, positive) in const [
                  ('Solde', '12 345,67 €', true),
                  ('Revenus', '+1 111,11 €', true),
                  ('Dépenses', '−987,10 €', false),
                  ('Épargne', '+80,00 €', true),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: FamiliarTokens.space1),
                    child: Row(
                      children: [
                        Expanded(child: Text(label, style: t.bodyLarge)),
                        Text(
                          amount,
                          style: ext.money(t.titleMedium?.copyWith(color: positive ? ext.positive : ext.negative)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            gap,
            _Card(
              title: 'Progression',
              children: [
                Text('Budget courses : 62 %', style: ext.money(t.bodyMedium)),
                small,
                const LinearProgressIndicator(value: .62, minHeight: 8, semanticsLabel: 'Budget courses'),
                small,
                const Align(
                  alignment: Alignment.centerLeft,
                  child: CircularProgressIndicator(value: .35, semanticsLabel: 'Objectif d’épargne'),
                ),
              ],
            ),
            gap,
            _Card(
              title: 'Graphique',
              children: [_DonutSample(colors: chartPalette(palette))],
            ),
            gap,
            _Card(
              title: 'Messages',
              children: [
                Wrap(
                  spacing: FamiliarTokens.space2,
                  runSpacing: FamiliarTokens.space2,
                  children: [
                    OutlinedButton(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Opération enregistrée.'),
                          action: SnackBarAction(label: 'Annuler', onPressed: () {}),
                        ),
                      ),
                      child: const Text('Afficher un message'),
                    ),
                    OutlinedButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Supprimer l’opération ?'),
                          content: const Text('Cette action est définitive.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Annuler')),
                            FilledButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Supprimer')),
                          ],
                        ),
                      ),
                      child: const Text('Ouvrir une boîte de dialogue'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GlassCard(
      padding: const EdgeInsets.all(FamiliarTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: FamiliarTokens.space3),
          ...children,
        ],
      ),
    );
  }
}

/// Petit anneau d'exemple avec la palette des catégories.
class _DonutSample extends StatelessWidget {
  const _DonutSample({required this.colors});

  final List<Color> colors;

  static const _labels = ['Logement', 'Courses', 'Transport', 'Loisirs', 'Santé', 'Autres'];
  static const _values = [38.0, 22.0, 14.0, 11.0, 8.0, 7.0];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ext = FamiliarExt.of(context);
    return Wrap(
      spacing: FamiliarTokens.space5,
      runSpacing: FamiliarTokens.space3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          label:
              'Répartition des dépenses : '
              '${[for (var i = 0; i < _labels.length; i++) '${_labels[i]} ${_values[i].round()} %'].join(', ')}',
          child: SizedBox.square(
            dimension: 120,
            child: CustomPaint(
              painter: _DonutPainter(values: _values, colors: colors, track: ext.border),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _labels.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: FamiliarTokens.space2),
                      Text('${_labels[i]}  ', style: t.bodyMedium),
                      Text('${_values[i].round()} %', style: ext.money(t.bodyMedium?.copyWith(color: ext.mute))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: FamiliarTokens.space1,
          runSpacing: FamiliarTokens.space1,
          children: [
            for (final c in colors)
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(FamiliarTokens.space1)),
              ),
          ],
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.values, required this.colors, required this.track});

  final List<double> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * .18;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    final total = values.fold<double>(0, (a, b) => a + b);
    var start = -math.pi / 2;
    const gapRad = .04;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2;
      canvas.drawArc(
        rect,
        start + gapRad / 2,
        math.max(0, sweep - gapRad),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = colors[i % colors.length],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.values != values || old.colors != colors || old.track != track;
}
