import 'package:flutter/material.dart';

import '../../core/color_utils.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';

/// Galerie du thème : tous les composants d'un coup d'œil.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});
  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  bool sw = true;
  double slider = 0.6;
  String seg = 'm';

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final t = Theme.of(context).textTheme;
    final swatches = <(String, Color)>[
      ('bg', s.bg), ('ink', s.ink), ('mute', s.mute), ('accent', s.accent),
      ('lueur 1', s.plasma1), ('lueur 2', s.plasma2), ('danger', s.danger), ('ok', s.ok),
    ];
    return AppPage(
      title: 'Galerie du thème',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          const SectionLabel('Couleurs et contrastes (WCAG)'),
          GlassCard(
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final (n, c) in swatches)
                SizedBox(
                  width: 72,
                  child: Column(children: [
                    Container(height: 40, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12), border: Border.all(color: s.sheen.withValues(alpha: 0.15)))),
                    Text(n, style: const TextStyle(fontSize: 11)),
                    Text('${contrastRatio(c, s.bg).toStringAsFixed(1)}:1', style: TextStyle(fontSize: 10, color: s.mute)),
                  ]),
                ),
            ]),
          ),
          const SectionLabel('Textes'),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GlowText('Titre lumineux', style: t.headlineMedium),
              Text('Titre de section', style: t.titleLarge),
              Text('Texte courant, lisible sur toutes les surfaces.', style: t.bodyLarge),
              Text('Texte secondaire', style: TextStyle(color: s.mute)),
              Text('PETIT LIBELLÉ', style: t.labelSmall),
              const SizedBox(height: 8),
              const Row(children: [
                AmountText(123456, 'EUR', colored: true, showSign: true),
                SizedBox(width: 16),
                AmountText(-4550, 'EUR', colored: true, showSign: true),
                SizedBox(width: 16),
                AmountText(0, 'EUR', colored: true),
              ]),
            ]),
          ),
          const SectionLabel('Cartes'),
          const GlassCard(hero: true, child: Text('Carte héros (halo renforcé)')),
          const SizedBox(height: 10),
          const GlassCard(child: Text('Carte standard')),
          const SectionLabel('Boutons'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: () {}, child: const Text('Principal')),
            OutlinedButton(onPressed: () {}, child: const Text('Secondaire')),
            TextButton(onPressed: () {}, child: const Text('Texte')),
            FilledButton(onPressed: null, child: const Text('Désactivé')),
            FloatingActionButton.small(onPressed: () {}, heroTag: 'g', child: const Icon(Icons.add_rounded)),
          ]),
          const SectionLabel('Puces et sélecteurs'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            const Chip(label: Text('Puce')),
            ChoiceChip(label: const Text('Choisie'), selected: true, onSelected: (_) {}),
            FilterChip(label: const Text('Filtre'), selected: false, onSelected: (_) {}),
            ActionChip(avatar: const Icon(Icons.event_rounded, size: 18), label: const Text('Action'), onPressed: () {}),
          ]),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'j', label: Text('Jour')), ButtonSegment(value: 'm', label: Text('Mois')), ButtonSegment(value: 'a', label: Text('Année'))],
            selected: {seg},
            onSelectionChanged: (v) => setState(() => seg = v.first),
          ),
          SwitchListTile(value: sw, onChanged: (v) => setState(() => sw = v), title: const Text('Interrupteur')),
          Slider(value: slider, onChanged: (v) => setState(() => slider = v)),
          const SectionLabel('Champs'),
          const TextField(decoration: InputDecoration(labelText: 'Champ de saisie', prefixIcon: Icon(Icons.search_rounded))),
          const SectionLabel('Progression et icônes'),
          GlassCard(
            child: Column(children: [
              ClipRRect(borderRadius: BorderRadius.circular(99), child: const LinearProgressIndicator(value: 0.45, minHeight: 10)),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: 0.85, minHeight: 10, color: s.accent)),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: 1, minHeight: 10, color: s.danger)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in ['products', 'home', 'transport', 'cafe', 'heart', 'game', 'bank', 'present'])
                  IconBadge(icon: iconFor(k), color: s.accent, label: k),
              ]),
            ]),
          ),
          const SectionLabel('Retours'),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: () => toast(context, 'Message éphémère'), child: const Text('Snackbar')),
            OutlinedButton(onPressed: () => confirm(context, 'Boîte de dialogue', 'Contenu de la boîte.'), child: const Text('Dialogue')),
          ]),
        ],
      ),
    );
  }
}
