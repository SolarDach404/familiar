import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/contrast.dart';
import '../../theme/theme_controller.dart';
import '../common/widgets.dart';
import 'icon_catalog.dart';

/// Fiche de création / modification d'une catégorie. Renvoie l'id créé ou modifié.
Future<int?> showCategoryEditor(BuildContext context, {required TxType type, Category? category, int? parentId}) =>
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: CategoryEditSheet(type: type, category: category, parentId: parentId),
      ),
    );

class CategoryEditSheet extends ConsumerStatefulWidget {
  const CategoryEditSheet({super.key, required this.type, this.category, this.parentId});
  final TxType type;
  final Category? category;
  final int? parentId;

  @override
  ConsumerState<CategoryEditSheet> createState() => _CategoryEditSheetState();
}

class _CategoryEditSheetState extends ConsumerState<CategoryEditSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.category?.name ?? '');
  late final TextEditingController _budget = TextEditingController();
  late String _icon = widget.category?.icon ?? 'category';
  int? _color;
  late int? _parent = widget.category?.parentId ?? widget.parentId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _color = widget.category?.color;
    final id = widget.category?.id;
    if (id != null) {
      ref.read(categoryRepositoryProvider).budgets().then((b) {
        final v = b[id];
        if (v != null && mounted) _budget.text = format(Money(v, 'EUR'), symbol: false).trim();
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(categoryRepositoryProvider);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Donne un nom à la catégorie');
      return;
    }
    int? budget;
    if (_budget.text.trim().isNotEmpty) {
      try {
        budget = parseCents(_budget.text);
      } on FormatException {
        setState(() => _error = 'Budget invalide');
        return;
      }
    }
    final color = _color ?? chartPalette(ref.read(familiarPaletteProvider)).first.toARGB32();
    try {
      int id;
      final c = widget.category;
      if (c == null) {
        id = await repo.create(name: name, type: widget.type, icon: _icon, color: color, parentId: _parent);
      } else {
        id = c.id;
        await repo.update(id, name: name, icon: _icon, color: color);
        if (_parent != c.parentId) await repo.setParent(id, _parent);
      }
      await repo.setBudget(id, budget);
      if (mounted) Navigator.pop(context, id);
    } on ArgumentError catch (e) {
      setState(() => _error = '${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final parents = cats
        .where((c) => c.type == widget.type && c.parentId == null && c.id != widget.category?.id && !c.archived)
        .toList();
    final hasChildren = widget.category != null && cats.any((c) => c.parentId == widget.category!.id);
    final palette = chartPalette(ref.watch(familiarPaletteProvider));
    final t = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie', style: t.textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(children: [
            InkWell(
              customBorder: const CircleBorder(),
              onTap: _pickIcon,
              child: Tooltip(
                message: "Choisir l'icône",
                child: CategoryAvatar(iconKey: _icon, color: _color ?? palette.first.toARGB32(), size: 52),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _name,
                autofocus: widget.category == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'Nom', errorText: _error),
                onSubmitted: (_) => _save(),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Text('Couleur', style: t.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in palette)
              _Swatch(color: c, selected: _color == c.toARGB32(), onTap: () => setState(() => _color = c.toARGB32())),
            ActionChip(
              avatar: const Icon(Icons.colorize_rounded, size: 18),
              label: const Text('Libre'),
              onPressed: _pickFreeColor,
            ),
          ]),
          const SizedBox(height: 16),
          if (!hasChildren)
            DropdownButtonFormField<int?>(
              initialValue: _parent,
              decoration: const InputDecoration(labelText: 'Dans la catégorie (sous-catégorie)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('— Aucune (catégorie principale)')),
                for (final p in parents) DropdownMenuItem(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _parent = v),
            ),
          const SizedBox(height: 16),
          if (widget.type == TxType.expense)
            TextField(
              controller: _budget,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Budget mensuel (facultatif)', suffixText: '€'),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check_rounded), label: const Text('Enregistrer')),
        ]),
      ),
    );
  }

  Future<void> _pickIcon() async {
    final k = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => const FractionallySizedBox(heightFactor: .8, child: IconPicker()),
    );
    if (k != null) setState(() => _icon = k);
  }

  Future<void> _pickFreeColor() async {
    var hue = HSLColor.fromColor(Color(_color ?? 0xFF2196F3)).hue;
    final picked = await showDialog<Color>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final col = HSLColor.fromAHSL(1, hue, .65, .55).toColor();
          return AlertDialog(
            title: const Text('Couleur libre'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(height: 48, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(24))),
              Slider(
                value: hue,
                max: 359,
                label: 'Teinte',
                semanticFormatterCallback: (v) => 'Teinte ${v.round()}',
                onChanged: (v) => set(() => hue = v),
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(c, col), child: const Text('Choisir')),
            ],
          );
        },
      ),
    );
    if (picked != null) setState(() => _color = picked.toARGB32());
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Couleur',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface, width: selected ? 3 : 0),
            ),
          ),
        ),
      );
}

/// Grille d'icônes avec recherche, classée par thème.
class IconPicker extends StatefulWidget {
  const IconPicker({super.key});
  @override
  State<IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<IconPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final groups = _q.isEmpty
        ? iconGroups
        : {'Résultats': searchIcons(_q)};
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Chercher (ex. café, voiture)'),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          for (final g in groups.entries) ...[
            SectionTitle(g.key),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final i in g.value)
                IconButton.filledTonal(
                  tooltip: i.words.split(' ').first,
                  onPressed: () => Navigator.pop(context, i.key),
                  icon: Icon(i.icon),
                ),
            ]),
          ],
          if (groups.values.every((l) => l.isEmpty))
            Text('Aucune icône', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
        ]),
      ),
    ]);
  }
}
