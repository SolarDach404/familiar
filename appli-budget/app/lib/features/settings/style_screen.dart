import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../theme/theme.dart';
import 'theme_gallery_screen.dart';

/// Noms des 8 couleurs, dans l'ordre des jetons.
const List<String> _tokenLabels = [
  'Fond',
  'Fond secondaire',
  'Texte',
  'Texte discret',
  'Accent',
  'Halo 1',
  'Halo 2',
  'Halo 3',
];

String _themeLabel(String id) {
  if (id == kPersoThemeId) return 'Perso';
  final p = builtinPalette(id);
  if (p == null) return id;
  return p.briefing != null ? 'Briefing ${p.label}' : p.label;
}

String _fr(double v) => (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)).replaceAll('.', ',');

/// Écran « Style » : thèmes, couleurs Perso, partage, fonds d'écran,
/// thème automatique, mode économie.
class StyleScreen extends ConsumerWidget {
  const StyleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Style')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(FamiliarTokens.space4),
          children: const [
            _ThemeSection(),
            _Gap(),
            _CustomColorsSection(),
            _Gap(),
            _ShareSection(),
            _Gap(),
            _WallpaperSection(),
            _Gap(),
            _AutoThemeSection(),
            _Gap(),
            _EcoSection(),
          ],
        ),
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => const SizedBox(height: FamiliarTokens.space4);
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ext = FamiliarExt.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(FamiliarTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: FamiliarTokens.space1),
            Text(subtitle!, style: t.bodySmall?.copyWith(color: ext.mute)),
          ],
          const SizedBox(height: FamiliarTokens.space3),
          ...children,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Thèmes

class _ThemeSection extends ConsumerWidget {
  const _ThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(themeControllerProvider);
    final ctrl = ref.read(themeControllerProvider.notifier);
    final t = Theme.of(context).textTheme;
    final ext = FamiliarExt.of(context);
    final palettes = [...kFamiliarPalettes, if (s.custom != null) FamiliarPalette.custom(s.custom!)];
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: FamiliarTokens.space2),
      child: Text(text, style: t.labelLarge?.copyWith(color: ext.mute)),
    );
    return _Section(
      title: 'Thème',
      children: [
        label('Briefing — accent'),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            for (final pal in briefingPalettes(s.look))
              _Swatch(palette: pal, selected: pal.id == s.themeId, onTap: () => ctrl.setTheme(pal.id)),
          ],
        ),
        const SizedBox(height: FamiliarTokens.space3),
        label('Briefing — style'),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            for (final l in BriefingLook.values)
              ChoiceChip(
                label: Text(l.label),
                selected: l == s.look && isBriefingId(s.themeId),
                onSelected: (_) => ctrl.setLook(l),
              ),
          ],
        ),
        const SizedBox(height: FamiliarTokens.space4),
        label('Familiar Perso'),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            for (final pal in palettes)
              _Swatch(palette: pal, selected: pal.id == s.themeId, onTap: () => ctrl.setTheme(pal.id)),
            if (s.custom == null)
              _Swatch(
                palette: FamiliarPalette.custom(s.palette.hexes),
                selected: false,
                onTap: () => ctrl.setCustom(s.palette.hexes),
                caption: 'Perso (créer)',
              ),
          ],
        ),
        const SizedBox(height: FamiliarTokens.space3),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            FilledButton.icon(
              onPressed: ctrl.nextTheme,
              icon: const Icon(Icons.palette_outlined),
              label: const Text('Thème suivant'),
            ),
            OutlinedButton.icon(
              onPressed: ctrl.surprise,
              icon: const Icon(Icons.casino_outlined),
              label: const Text('Surprise me'),
            ),
            TextButton.icon(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ThemeGalleryScreen())),
              icon: const Icon(Icons.widgets_outlined),
              label: const Text('Galerie du thème'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Vignette d'un thème : fond, carte, accent et nom.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.onTap, this.caption});

  final FamiliarPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
    final t = Theme.of(context).textTheme;
    final name = caption ?? palette.label;
    final br = BorderRadius.circular(FamiliarTokens.radiusField);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Thème $name',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: Container(
          width: 96,
          padding: const EdgeInsets.all(FamiliarTokens.space2),
          decoration: BoxDecoration(
            color: palette.bg,
            borderRadius: br,
            border: Border.all(color: selected ? ext.acc : ext.border, width: selected ? 3 : ext.borderWidth),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final c in [palette.w1, palette.w2, palette.acc])
                    Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(right: FamiliarTokens.space1),
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.ink.withValues(alpha: FamiliarTokens.borderAlpha)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: FamiliarTokens.space2),
              Text(
                name,
                style: t.labelLarge?.copyWith(
                  color: palette.ink,
                  fontFamily: palette.mono ? FamiliarTokens.monoFamily : null,
                ),
              ),
              Text('Aa', style: t.labelSmall?.copyWith(color: palette.mute)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Couleurs Perso

class _CustomColorsSection extends ConsumerWidget {
  const _CustomColorsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(themeControllerProvider);
    final ctrl = ref.read(themeControllerProvider.notifier);
    final hexes = s.custom ?? s.palette.hexes;
    final ext = FamiliarExt.of(context);
    return _Section(
      title: 'Couleurs Perso',
      subtitle: s.custom == null
          ? 'Modifier une couleur crée le thème Perso à partir du thème actuel.'
          : 'Touchez une couleur pour la modifier.',
      children: [
        for (var i = 0; i < 8; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colorFromHex(hexes[i]),
                shape: BoxShape.circle,
                border: Border.all(color: ext.border, width: ext.borderWidth),
              ),
            ),
            title: Text(_tokenLabels[i]),
            subtitle: Text(hexes[i], style: ext.money()),
            trailing: const Icon(Icons.edit_outlined, semanticLabel: 'Modifier'),
            onTap: () async {
              final v = await showFamiliarColorPicker(context, initial: hexes[i], title: _tokenLabels[i]);
              if (v != null) ctrl.setCustomColor(i, v);
            },
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Partage + couleurs du fond

class _ShareSection extends ConsumerWidget {
  const _ShareSection();

  Future<void> _paste(BuildContext context, WidgetRef ref) async {
    final ctrl = ref.read(themeControllerProvider.notifier);
    final code = await showDialog<String>(context: context, builder: (_) => const _PasteDialog());
    if (code == null || !context.mounted) return;
    _snack(context, ctrl.importCode(code) ? 'Thème importé.' : 'Code invalide');
  }

  Future<void> _fromWallpaper(BuildContext context, WidgetRef ref) async {
    try {
      final ok = await ref.read(themeControllerProvider.notifier).themeFromCurrentWallpaper();
      if (context.mounted) _snack(context, ok ? 'Thème tiré du fond d’écran.' : 'Aucun fond d’écran choisi.');
    } on Object {
      if (context.mounted) _snack(context, 'Image illisible.');
    }
  }

  Future<void> _fromPhoto(BuildContext context, WidgetRef ref) async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      await ref.read(themeControllerProvider.notifier).themeFromImage(await files.first.readAsBytes());
      if (context.mounted) _snack(context, 'Thème tiré de la photo.');
    } on Object {
      if (context.mounted) _snack(context, 'Image illisible.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasWp = ref.watch(themeControllerProvider.select((s) => s.effectiveWallpaper != null));
    return _Section(
      title: 'Partager et générer',
      children: [
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final code = ref.read(themeControllerProvider.notifier).exportCode();
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) _snack(context, 'Code du thème copié.');
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copier le code'),
            ),
            OutlinedButton.icon(
              onPressed: () => _paste(context, ref),
              icon: const Icon(Icons.content_paste_outlined),
              label: const Text('Coller un code'),
            ),
          ],
        ),
        const SizedBox(height: FamiliarTokens.space4),
        Text('Couleurs du fond', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: FamiliarTokens.space2),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            OutlinedButton.icon(
              onPressed: hasWp ? () => _fromWallpaper(context, ref) : null,
              icon: const Icon(Icons.wallpaper_outlined),
              label: const Text('Depuis le fond d’écran'),
            ),
            OutlinedButton.icon(
              onPressed: () => _fromPhoto(context, ref),
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Depuis une photo'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Coller un code'),
      content: TextField(
        controller: _c,
        autofocus: true,
        autocorrect: false,
        minLines: 1,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Code de thème', hintText: 'FD-…'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.of(context).pop(_c.text), child: const Text('Importer')),
      ],
    );
  }
}

// ---------------------------------------------------------------- Fonds d'écran

class _WallpaperSection extends ConsumerWidget {
  const _WallpaperSection();

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final ctrl = ref.read(themeControllerProvider.notifier);
    if (ref.read(themeControllerProvider).imported.length >= kMaxImportedWallpapers) {
      _snack(context, '8 fonds importés maximum : supprimez-en un d’abord.');
      return;
    }
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final f = files.first;
      await ctrl.addWallpaper(await f.readAsBytes(), f.extension ?? 'jpg');
    } on FormatException catch (e) {
      if (context.mounted) _snack(context, e.message);
    } on StateError catch (e) {
      if (context.mounted) _snack(context, e.message);
    } on Object {
      if (context.mounted) _snack(context, 'Image illisible.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(themeControllerProvider);
    final ctrl = ref.read(themeControllerProvider.notifier);
    final current = s.effectiveWallpaper?.id;
    final dir = s.imported.isEmpty ? null : ref.watch(wallpaperDirProvider).value;
    final full = s.imported.length >= kMaxImportedWallpapers;
    final t = Theme.of(context).textTheme;
    return _Section(
      title: 'Fond d’écran',
      subtitle: 'Fonds intégrés, ou jusqu’à 8 images importées.',
      children: [
        SizedBox(
          height: 112,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _WallpaperTile(
                label: 'Aucun fond',
                selected: current == null,
                onTap: () => ctrl.setWallpaper(kNoWallpaper),
                child: const Icon(Icons.blur_on_outlined),
              ),
              for (final w in s.allWallpapers)
                _WallpaperTile(
                  label: w.label,
                  selected: current == w.id,
                  onTap: () => ctrl.setWallpaper(w.id),
                  onDelete: w.isBuiltin ? null : () => ctrl.deleteWallpaper(w.id),
                  image: w.asset != null
                      ? AssetImage(w.asset!)
                      : (dir == null ? null : FileImage(File(p.join(dir, w.fileName!)))),
                ),
              _WallpaperTile(
                label: full ? 'Maximum atteint' : 'Importer une image',
                selected: false,
                onTap: full ? null : () => _import(context, ref),
                child: const Icon(Icons.add_photo_alternate_outlined),
              ),
            ],
          ),
        ),
        const SizedBox(height: FamiliarTokens.space3),
        Text('Voile : ${s.veil} %', style: FamiliarExt.of(context).money(t.labelLarge)),
        Slider(
          value: s.veil.toDouble(),
          max: 100,
          divisions: 100,
          label: '${s.veil} %',
          semanticFormatterCallback: (v) => 'Voile ${v.round()} %',
          onChanged: (v) => ctrl.setVeil(v.round()),
        ),
      ],
    );
  }
}

class _WallpaperTile extends StatelessWidget {
  const _WallpaperTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onDelete,
    this.image,
    this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final ImageProvider? image;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ext = FamiliarExt.of(context);
    final br = BorderRadius.circular(FamiliarTokens.radiusField);
    return Padding(
      padding: const EdgeInsets.only(right: FamiliarTokens.space2),
      child: Stack(
        children: [
          Semantics(
            button: true,
            selected: selected,
            enabled: onTap != null,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              child: Container(
                width: 80,
                height: 112,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: ext.bg,
                  borderRadius: br,
                  border: Border.all(color: selected ? ext.acc : ext.border, width: selected ? 3 : ext.borderWidth),
                  image: image == null
                      ? null
                      : DecorationImage(image: ResizeImage(image!, width: 240), fit: BoxFit.cover),
                ),
                child: image == null ? Center(child: child) : null,
              ),
            ),
          ),
          if (onDelete != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton.filledTonal(
                tooltip: 'Supprimer ce fond',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Thème automatique

class _AutoThemeSection extends ConsumerWidget {
  const _AutoThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(themeControllerProvider);
    final ctrl = ref.read(themeControllerProvider.notifier);
    final cfg = s.autoTheme;
    final ids = s.themeIds;
    void update(AutoThemeConfig c) => ctrl.setAutoTheme(c);
    void setSlot(int i, AutoThemeSlot slot) => update(cfg.copyWith(slots: [...cfg.slots]..[i] = slot));
    final t = Theme.of(context).textTheme;
    final ext = FamiliarExt.of(context);
    return _Section(
      title: 'Thème automatique selon l’heure',
      subtitle: 'À chaque heure de début, le thème choisi s’applique. Votre choix manuel reste valable jusqu’à la plage suivante.',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Activer'),
          value: cfg.on,
          onChanged: (v) => update(cfg.copyWith(on: v)),
        ),
        for (var i = 0; i < cfg.slots.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: FamiliarTokens.space2),
            child: Row(
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text(cfg.slots[i].from, style: ext.money()),
                  onPressed: () async {
                    final parts = cfg.slots[i].from.split(':');
                    final initial = TimeOfDay(
                      hour: int.tryParse(parts.first) ?? 12,
                      minute: int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0,
                    );
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: initial,
                      helpText: 'Heure de début',
                      builder: (c, child) =>
                          MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
                    );
                    if (picked == null) return;
                    final hh = picked.hour.toString().padLeft(2, '0');
                    final mm = picked.minute.toString().padLeft(2, '0');
                    setSlot(i, cfg.slots[i].copyWith(from: '$hh:$mm'));
                  },
                ),
                const SizedBox(width: FamiliarTokens.space2),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: ids.contains(cfg.slots[i].themeId) ? cfg.slots[i].themeId : null,
                    hint: Text(_themeLabel(cfg.slots[i].themeId)),
                    items: [for (final id in ids) DropdownMenuItem(value: id, child: Text(_themeLabel(id)))],
                    onChanged: (v) {
                      if (v != null) setSlot(i, cfg.slots[i].copyWith(themeId: v));
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'Supprimer la plage',
                  icon: const Icon(Icons.close),
                  onPressed: () => update(cfg.copyWith(slots: [...cfg.slots]..removeAt(i))),
                ),
              ],
            ),
          ),
        Wrap(
          spacing: FamiliarTokens.space2,
          runSpacing: FamiliarTokens.space2,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ajouter une plage'),
              onPressed: cfg.slots.length >= AutoThemeConfig.maxSlots
                  ? null
                  : () => update(
                      cfg.copyWith(
                        slots: [
                          ...cfg.slots,
                          AutoThemeSlot(from: '12:00', themeId: ids.first),
                        ],
                      ),
                    ),
            ),
            TextButton(
              onPressed: cfg.on ? () => ctrl.runAuto(force: true) : null,
              child: const Text('Appliquer maintenant'),
            ),
          ],
        ),
        const SizedBox(height: FamiliarTokens.space3),
        Text('Fondu : ${_fr(cfg.fade)} s', style: ext.money(t.labelLarge)),
        Slider(
          value: cfg.fade,
          max: AutoThemeConfig.maxFade,
          divisions: 20,
          label: '${_fr(cfg.fade)} s',
          semanticFormatterCallback: (v) => 'Fondu ${_fr(v)} secondes',
          onChanged: (v) => update(cfg.copyWith(fade: (v * 2).round() / 2)),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Mode économie

class _EcoSection extends ConsumerWidget {
  const _EcoSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eco = ref.watch(themeControllerProvider.select((s) => s.eco));
    return _Section(
      title: 'Mode économie',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mode économie'),
          subtitle: const Text('Désactive le flou du verre et l’animation du fond.'),
          value: eco,
          onChanged: ref.read(themeControllerProvider.notifier).setEco,
        ),
      ],
    );
  }
}
