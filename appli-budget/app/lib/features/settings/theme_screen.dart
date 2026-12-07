import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/photo_palette.dart';
import '../../theme/theme_settings.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets.dart';
import '../../widgets/color_picker.dart';
import '../../widgets/common.dart';

/// Éditeur « Style » : style de surface, accent, thème Perso, code, auto.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final t = ref.watch(themeProvider);
    final ctl = ref.read(themeProvider.notifier);
    final colors = t.colors;
    return AppPage(
      title: 'Style',
      actions: [
        IconButton(
          tooltip: 'Galerie du thème',
          icon: const Icon(Icons.widgets_rounded),
          onPressed: () => context.push('/settings/gallery'),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          GlassCard(
            hero: true,
            radius: Metrics.heroRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('APERÇU', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 4),
                GlowText(
                  formatMoney(123456, 'EUR'),
                  style: Theme.of(context).textTheme.headlineLarge!
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                Text(t.label, style: TextStyle(color: s.mute)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => ctl.set(t.next()),
                      icon: const Icon(Icons.skip_next_rounded),
                      label: const Text('Thème suivant'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => ctl.set(
                        t.familiar != null
                            ? t.copyWith(
                                familiar: 'perso',
                                familiarCustom: familiarSurprise(),
                              )
                            : t.copyWith(custom: surprise()),
                      ),
                      icon: const Icon(Icons.casino_rounded),
                      label: const Text('Surprends-moi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SectionLabel('Famille de thèmes'),
          Center(
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Briefing'),
                  icon: Icon(Icons.auto_awesome_rounded),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Familiar'),
                  icon: Icon(Icons.dashboard_rounded),
                ),
              ],
              selected: {t.familiar != null},
              onSelectionChanged: (v) => ctl.set(
                v.first
                    ? t.copyWith(familiar: FamiliarTheme.calm.name)
                    : t.copyWith(briefing: true),
              ),
            ),
          ),
          if (t.familiar != null) _FamiliarSection(t: t, onChanged: ctl.set),
          if (t.familiar == null) ...[
            const SectionLabel('Style de surface'),
            SizedBox(
              height: 116,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final l in Look.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: _LookTile(
                        preview: BriefingStyle.resolve(
                          l,
                          colors,
                          animate: false,
                        ),
                        label: l.label,
                        selected:
                            t.look == l && !t.autoByHour && !t.followSystem,
                        onTap: () => ctl.set(
                          t.copyWith(
                            look: l,
                            autoByHour: false,
                            followSystem: false,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SectionLabel('Accent'),
            GlassCard(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final a in Accent.values)
                    _AccentDot(
                      label: a.label,
                      colors: AccentColors.of(a),
                      selected: t.custom == null && t.accent == a,
                      onTap: () =>
                          ctl.set(t.copyWith(accent: a, clearCustom: true)),
                    ),
                  _AccentDot(
                    label: 'Perso',
                    colors: t.custom ?? colors,
                    selected: t.custom != null,
                    onTap: () => ctl.set(t.copyWith(custom: colors)),
                  ),
                ],
              ),
            ),
            if (t.custom != null) ...[
              const SectionLabel('Thème Perso'),
              _CustomEditor(
                colors: t.custom!,
                onChanged: (c) => ctl.set(t.copyWith(custom: c)),
              ),
            ],
            const SectionLabel('Partager / importer'),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectableText(
                    ThemeCode.encode(t.look, colors),
                    style: TextStyle(
                      color: s.mute,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('Copier le code'),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: ThemeCode.encode(t.look, colors),
                            ),
                          );
                          if (context.mounted) toast(context, 'Code copié');
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.paste_rounded),
                        label: const Text('Coller un code'),
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          final r = ThemeCode.decode(data?.text ?? '');
                          if (r == null) {
                            if (context.mounted)
                              toast(
                                context,
                                'Pas de code BR- valide dans le presse-papiers',
                              );
                            return;
                          }
                          ctl.set(
                            t.copyWith(
                              look: r.$1,
                              custom: r.$2,
                              autoByHour: false,
                              followSystem: false,
                            ),
                          );
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.image_rounded),
                        label: const Text('Couleurs d\'une photo'),
                        onPressed: () async {
                          final f = await FilePicker.pickFile(
                            type: FileType.image,
                          );
                          if (f == null) return;
                          final p = await paletteFromImage(
                            await f.readAsBytes(),
                          );
                          if (p == null) {
                            if (context.mounted)
                              toast(
                                context,
                                'Pas assez de couleurs dans cette image',
                              );
                            return;
                          }
                          ctl.set(t.copyWith(custom: p));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SectionLabel('Automatique'),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  SwitchListTile(
                    value: t.followSystem,
                    onChanged: (v) => ctl.set(
                      t.copyWith(
                        followSystem: v,
                        autoByHour: v ? false : t.autoByHour,
                      ),
                    ),
                    title: const Text(
                      'Suivre le mode clair/sombre du téléphone',
                    ),
                    subtitle: const Text(
                      'Clair : Porcelaine. Sombre : ton style.',
                    ),
                  ),
                  SwitchListTile(
                    value: t.autoByHour,
                    onChanged: (v) => ctl.set(
                      t.copyWith(
                        autoByHour: v,
                        followSystem: v ? false : t.followSystem,
                      ),
                    ),
                    title: const Text('Changer de style selon l\'heure'),
                  ),
                  if (t.autoByHour) ...[
                    _HourRow(
                      label: 'Jour, à partir de',
                      hour: t.dayStartHour,
                      look: t.dayLook,
                      onHour: (h) => ctl.set(t.copyWith(dayStartHour: h)),
                      onLook: (l) => ctl.set(t.copyWith(dayLook: l)),
                    ),
                    _HourRow(
                      label: 'Nuit, à partir de',
                      hour: t.nightStartHour,
                      look: t.nightLook,
                      onHour: (h) => ctl.set(t.copyWith(nightStartHour: h)),
                      onLook: (l) => ctl.set(t.copyWith(nightLook: l)),
                    ),
                  ],
                  SwitchListTile(
                    value: t.economy,
                    onChanged: (v) => ctl.set(t.copyWith(economy: v)),
                    title: const Text('Mode économie'),
                    subtitle: const Text(
                      'Sans animation ni flou (batterie, vieux téléphones).',
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (t.familiar != null) ...[
            const SectionLabel('Économie'),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SwitchListTile(
                value: t.economy,
                onChanged: (v) => ctl.set(t.copyWith(economy: v)),
                title: const Text('Mode économie'),
                subtitle: const Text(
                  'Sans animation ni flou (batterie, vieux téléphones).',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LookTile extends StatelessWidget {
  const _LookTile({
    required this.preview,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final BriefingStyle preview;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Style $label',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? context.bs.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Theme(
              data: buildTheme(preview),
              child: AuroraBackground(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: GlassCard(
                          radius: 14,
                          padding: const EdgeInsets.all(8),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 34,
                              height: 6,
                              decoration: BoxDecoration(
                                color: preview.accent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: TextStyle(
                          color: preview.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final AccentColors colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Accent $label',
      child: InkResponse(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: [
                    colors.primary,
                    colors.plasma1,
                    colors.plasma2,
                    colors.primary,
                  ],
                ),
                border: Border.all(
                  color: selected ? s.ink : Colors.transparent,
                  width: 3,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.6),
                          blurRadius: 14,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: selected ? s.ink : s.mute),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomEditor extends StatefulWidget {
  const _CustomEditor({required this.colors, required this.onChanged});
  final AccentColors colors;
  final ValueChanged<AccentColors> onChanged;
  @override
  State<_CustomEditor> createState() => _CustomEditorState();
}

class _CustomEditorState extends State<_CustomEditor> {
  int slot = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final current = [c.primary, c.plasma1, c.plasma2][slot];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Accent')),
              ButtonSegment(value: 1, label: Text('Lueur 1')),
              ButtonSegment(value: 2, label: Text('Lueur 2')),
            ],
            selected: {slot},
            onSelectionChanged: (v) => setState(() => slot = v.first),
          ),
          const SizedBox(height: 12),
          ColorChooser(
            value: current,
            palette: [
              for (final a in Accent.values) ...[
                a.primary,
                a.plasma1,
                a.plasma2,
              ],
            ],
            onChanged: (v) => widget.onChanged(switch (slot) {
              0 => AccentColors(v, c.plasma1, c.plasma2),
              1 => AccentColors(c.primary, v, c.plasma2),
              _ => AccentColors(c.primary, c.plasma1, v),
            }),
          ),
        ],
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({
    required this.label,
    required this.hour,
    required this.look,
    required this.onHour,
    required this.onLook,
  });
  final String label;
  final int hour;
  final Look look;
  final ValueChanged<int> onHour;
  final ValueChanged<Look> onLook;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        DropdownButton<int>(
          value: hour,
          items: [
            for (var h = 0; h < 24; h++)
              DropdownMenuItem(value: h, child: Text('${h}h')),
          ],
          onChanged: (v) => v == null ? null : onHour(v),
        ),
        const SizedBox(width: 8),
        DropdownButton<Look>(
          value: look,
          items: [
            for (final l in Look.values)
              DropdownMenuItem(value: l, child: Text(l.label)),
          ],
          onChanged: (v) => v == null ? null : onLook(v),
        ),
      ],
    ),
  );
}

/// Thèmes du dashboard Familiar Perso : 9 thèmes + Perso (8 couleurs),
/// code FD- compatible avec le dashboard, couleurs d'une photo, fond d'écran.
class _FamiliarSection extends StatefulWidget {
  const _FamiliarSection({required this.t, required this.onChanged});
  final ThemeSettings t;
  final ValueChanged<ThemeSettings> onChanged;
  @override
  State<_FamiliarSection> createState() => _FamiliarSectionState();
}

class _FamiliarSectionState extends State<_FamiliarSection> {
  int slot = 4; // accent

  static const _names = [
    'Fond',
    'Surface',
    'Texte',
    'Texte 2',
    'Accent',
    'Lueur 1',
    'Lueur 2',
    'Lueur 3',
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final t = widget.t;
    final set = widget.onChanged;
    final current = t.familiarPalette ?? FamiliarTheme.calm.palette;
    final perso = t.familiarCustom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Thème Familiar'),
        SizedBox(
          height: 116,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in FamiliarTheme.values)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _LookTile(
                    preview: BriefingStyle.familiar(f.palette, animate: false),
                    label: f.label,
                    selected: t.familiar == f.name,
                    onTap: () => set(t.copyWith(familiar: f.name)),
                  ),
                ),
              if (perso != null)
                _LookTile(
                  preview: BriefingStyle.familiar(perso, animate: false),
                  label: 'Perso',
                  selected: t.familiar == 'perso',
                  onTap: () => set(t.copyWith(familiar: 'perso')),
                ),
            ],
          ),
        ),
        const SectionLabel('Perso (8 couleurs)'),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < 8; i++)
                    ChoiceChip(
                      avatar: CircleAvatar(
                        backgroundColor: current.colors[i],
                        radius: 8,
                      ),
                      label: Text(_names[i]),
                      selected: slot == i,
                      onSelected: (_) => setState(() => slot = i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ColorChooser(
                value: current.colors[slot],
                palette: [
                  for (final f in FamiliarTheme.values) f.palette.colors[slot],
                ],
                onChanged: (v) {
                  final c = [...current.colors]..[slot] = v;
                  set(
                    t.copyWith(
                      familiar: 'perso',
                      familiarCustom: FamiliarPalette.fromList(c),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SectionLabel('Partager / importer (code FD- du dashboard)'),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                FamiliarCode.encode(current),
                style: TextStyle(
                  color: s.mute,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copier le code'),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: FamiliarCode.encode(current)),
                      );
                      if (context.mounted) toast(context, 'Code copié');
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.paste_rounded),
                    label: const Text('Coller un code'),
                    onPressed: () async {
                      final data = await Clipboard.getData(
                        Clipboard.kTextPlain,
                      );
                      final p = FamiliarCode.decode(data?.text ?? '');
                      if (p == null) {
                        if (context.mounted)
                          toast(
                            context,
                            'Pas de code FD- valide dans le presse-papiers',
                          );
                        return;
                      }
                      set(t.copyWith(familiar: 'perso', familiarCustom: p));
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.image_rounded),
                    label: const Text('Couleurs d\'une photo'),
                    onPressed: () async {
                      final f = await FilePicker.pickFile(type: FileType.image);
                      if (f == null) return;
                      final p = await familiarFromImage(await f.readAsBytes());
                      if (p == null) return;
                      set(t.copyWith(familiar: 'perso', familiarCustom: p));
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SectionLabel('Fond d\'écran'),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in Wallpaper.values)
                    ChoiceChip(
                      label: Text(w.label),
                      selected: t.effectiveWallpaper == w,
                      onSelected: (_) => set(t.copyWith(wallpaper: w)),
                    ),
                ],
              ),
              if (t.effectiveWallpaper != Wallpaper.none) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Voile'),
                    Expanded(
                      child: Slider(
                        value: t.veil.toDouble(),
                        max: 90,
                        divisions: 18,
                        label: '${t.veil} %',
                        onChanged: (v) => set(t.copyWith(veil: v.round())),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
