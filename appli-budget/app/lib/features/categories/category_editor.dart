import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets.dart';
import '../../widgets/color_picker.dart';
import '../../widgets/common.dart';

/// Ouvre la fiche catégorie (création ou modification).
/// Renvoie l'id de la catégorie enregistrée, ou null si annulé.
Future<int?> showCategoryEditor(BuildContext context,
    {Category? existing, TxType type = TxType.expense, int? parentId, bool compact = false}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: CategoryEditor(
          existing: existing, type: existing?.type ?? type, parentId: existing?.parentId ?? parentId, compact: compact),
    ),
  );
}

class CategoryEditor extends ConsumerStatefulWidget {
  const CategoryEditor({super.key, this.existing, required this.type, this.parentId, this.compact = false});
  final Category? existing;
  final TxType type;
  final int? parentId;

  /// Version courte (création à la volée depuis l'ajout rapide).
  final bool compact;

  @override
  ConsumerState<CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<CategoryEditor> {
  late final name = TextEditingController(text: widget.existing?.name ?? '');
  late final budget = TextEditingController(
      text: widget.existing?.monthlyBudget == null ? '' : centsToInput(widget.existing!.monthlyBudget!));
  late String icon = widget.existing?.icon ?? 'category';
  late Color color = Color(widget.existing?.color ?? categoryPalette.first.toARGB32());
  late int? parentId = widget.parentId;
  String? error;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final cats = ref.watch(categoriesProvider).value ?? [];
    final parents = cats
        .where((c) => c.type == widget.type && c.parentId == null && c.id != widget.existing?.id && (!c.archived || c.id == parentId))
        .toList();
    final hasKids = widget.existing != null && cats.any((c) => c.parentId == widget.existing!.id);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Row(children: [
            IconBadge(icon: iconFor(icon), color: color, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.existing == null
                    ? (widget.type == TxType.expense ? 'Nouvelle catégorie de dépense' : 'Nouvelle catégorie de revenu')
                    : 'Modifier la catégorie',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: name,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Nom', errorText: error),
          ),
          if (!hasKids) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: parentId,
              decoration: const InputDecoration(labelText: 'Dans la catégorie'),
              items: [
                const DropdownMenuItem(value: null, child: Text('— Aucune (catégorie principale)')),
                for (final p in parents) DropdownMenuItem(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => parentId = v),
            ),
          ],
          const SectionLabel('Icône'),
          _IconButtonRow(
            icon: icon,
            color: color,
            onPick: () async {
              final k = await showIconPicker(context, icon);
              if (k != null) setState(() => icon = k);
            },
          ),
          const SectionLabel('Couleur'),
          ColorChooser(value: color, onChanged: (c) => setState(() => color = c)),
          if (!widget.compact) ...[
            const SizedBox(height: 16),
            AmountField(controller: budget, label: 'Budget mensuel (facultatif)', suffix: ref.watch(mainCurrencyProvider).value),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: saving ? null : _save,
            child: Text(widget.existing == null ? 'Créer' : 'Enregistrer'),
          ),
          if (widget.compact)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Tu pourras ajouter un budget plus tard dans Catégories.',
                  textAlign: TextAlign.center, style: TextStyle(color: s.mute, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final repo = ref.read(repoProvider);
    final n = name.text.trim();
    if (n.isEmpty) {
      setState(() => error = 'Donne un nom à la catégorie');
      return;
    }
    setState(() => saving = true);
    final b = budget.text.trim().isEmpty ? null : parseCents(budget.text);
    try {
      int id;
      if (widget.existing == null) {
        id = await repo.createCategory(
          name: n,
          type: widget.type,
          icon: icon,
          color: color.toARGB32(),
          parentId: parentId,
          monthlyBudget: b,
        );
      } else {
        id = widget.existing!.id;
        await repo.updateCategory(
          id,
          CategoriesCompanion(
            name: Value(n),
            icon: Value(icon),
            color: Value(color.toARGB32()),
            parentId: Value(parentId),
            monthlyBudget: Value(b),
          ),
        );
      }
      if (mounted) Navigator.pop(context, id);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        error = '${e.message}';
        saving = false;
      });
    }
  }
}

class _IconButtonRow extends StatelessWidget {
  const _IconButtonRow({required this.icon, required this.color, required this.onPick});
  final String icon;
  final Color color;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPick,
      icon: Icon(iconFor(icon), color: context.bs.readable(color)),
      label: const Text('Choisir une icône'),
    );
  }
}

/// Grille d'icônes avec recherche, classées par thème.
Future<String?> showIconPicker(BuildContext context, String current) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (c, scroll) => _IconGrid(current: current, scroll: scroll),
    ),
  );
}

class _IconGrid extends StatefulWidget {
  const _IconGrid({required this.current, required this.scroll});
  final String current;
  final ScrollController scroll;

  @override
  State<_IconGrid> createState() => _IconGridState();
}

class _IconGridState extends State<_IconGrid> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        TextField(
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded), hintText: 'Chercher (maison, café, santé…)'),
          onChanged: (v) => setState(() => q = v.toLowerCase().trim()),
        ),
        for (final g in iconGroups)
          if (q.isEmpty ||
              g.label.toLowerCase().contains(q) ||
              g.icons.keys.any((k) => k.contains(q))) ...[
            SectionLabel(g.label),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in g.icons.entries)
                  if (q.isEmpty || g.label.toLowerCase().contains(q) || e.key.contains(q))
                    Semantics(
                      button: true,
                      label: e.key,
                      selected: e.key == widget.current,
                      child: InkResponse(
                        onTap: () => Navigator.pop(context, e.key),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: e.key == widget.current
                                ? s.accent.withValues(alpha: 0.22)
                                : s.sheen.withValues(alpha: 0.05),
                            border: Border.all(
                                color: e.key == widget.current ? s.accent : s.sheen.withValues(alpha: 0.08)),
                          ),
                          child: Icon(e.value, color: s.ink),
                        ),
                      ),
                    ),
              ],
            ),
          ],
      ],
    );
  }
}
