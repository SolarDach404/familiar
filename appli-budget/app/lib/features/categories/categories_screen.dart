import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import 'category_editor.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});
  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: 2, vsync: this);
  bool showArchived = false;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Catégories',
      actions: [
        IconButton(
          tooltip: showArchived ? 'Masquer les archivées' : 'Voir les archivées',
          icon: Icon(showArchived ? Icons.inventory_2_rounded : Icons.inventory_2_outlined),
          onPressed: () => setState(() => showArchived = !showArchived),
        ),
      ],
      bottom: TabBar(controller: tabs, tabs: const [Tab(text: 'Dépenses'), Tab(text: 'Revenus')]),
      fab: FloatingActionButton.extended(
        onPressed: () => showCategoryEditor(context,
            type: tabs.index == 0 ? TxType.expense : TxType.income),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle catégorie'),
      ),
      body: TabBarView(controller: tabs, children: [
        _CategoryList(type: TxType.expense, showArchived: showArchived),
        _CategoryList(type: TxType.income, showArchived: showArchived),
      ]),
    );
  }
}

class _CategoryList extends ConsumerWidget {
  const _CategoryList({required this.type, required this.showArchived});
  final TxType type;
  final bool showArchived;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(categoriesProvider).value ?? [];
    final cur = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final ofType = all.where((c) => c.type == type && (showArchived || !c.archived)).toList();
    final tops = ofType.where((c) => c.parentId == null).toList();
    if (tops.isEmpty) {
      return const EmptyState('Aucune catégorie. Crée la première avec le bouton +.');
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: tops.length,
      buildDefaultDragHandles: false,
      onReorderItem: (from, to) {
        final ids = tops.map((c) => c.id).toList();
        ids.insert(to, ids.removeAt(from));
        // Les autres types gardent leur ordre relatif.
        final others = all.where((c) => !(c.type == type && c.parentId == null)).map((c) => c.id);
        ref.read(repoProvider).reorderCategories([...ids, ...others]);
      },
      itemBuilder: (context, i) {
        final c = tops[i];
        final kids = ofType.where((k) => k.parentId == c.id).toList();
        return Padding(
          key: ValueKey(c.id),
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(children: [
              _CatTile(c, cur, drag: ReorderableDragStartListener(
                index: i,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_indicator_rounded, semanticLabel: 'Déplacer'),
                ),
              )),
              for (final k in kids)
                Padding(padding: const EdgeInsets.only(left: 28), child: _CatTile(k, cur)),
            ]),
          ),
        );
      },
    );
  }
}

class _CatTile extends ConsumerWidget {
  const _CatTile(this.c, this.currency, {this.drag});
  final Category c;
  final String currency;
  final Widget? drag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: IconBadge(icon: iconFor(c.icon), color: Color(c.color), size: c.parentId == null ? 40 : 32),
      title: Text(c.name,
          style: TextStyle(
              decoration: c.archived ? TextDecoration.lineThrough : null,
              color: c.archived ? s.mute : s.ink)),
      subtitle: c.monthlyBudget == null ? null : Text('Budget : ${formatMoney(c.monthlyBudget!, currency)} / mois'),
      trailing: drag ?? const Icon(Icons.more_vert_rounded, semanticLabel: 'Actions'),
      onTap: () => _actions(context, ref),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repoProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c2) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(c.name, style: Theme.of(context).textTheme.titleMedium)),
          ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('Modifier'), onTap: () => Navigator.pop(c2, 'edit')),
          if (c.parentId == null)
            ListTile(leading: const Icon(Icons.subdirectory_arrow_right_rounded), title: const Text('Ajouter une sous-catégorie'), onTap: () => Navigator.pop(c2, 'sub')),
          ListTile(leading: const Icon(Icons.merge_rounded), title: const Text('Fusionner dans…'), onTap: () => Navigator.pop(c2, 'merge')),
          ListTile(
              leading: Icon(c.archived ? Icons.unarchive_rounded : Icons.archive_rounded),
              title: Text(c.archived ? 'Désarchiver' : 'Archiver'),
              onTap: () => Navigator.pop(c2, 'archive')),
          ListTile(
              leading: Icon(Icons.delete_rounded, color: context.bs.danger),
              title: Text('Supprimer…', style: TextStyle(color: context.bs.danger)),
              onTap: () => Navigator.pop(c2, 'delete')),
        ]),
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'edit':
        await showCategoryEditor(context, existing: c);
      case 'sub':
        await showCategoryEditor(context, type: c.type, parentId: c.id);
      case 'archive':
        await repo.archiveCategory(c.id, !c.archived);
      case 'merge':
        final target = await _pickTarget(context, ref, 'Fusionner « ${c.name} » dans…', allowNone: false);
        if (target == null || !context.mounted) return;
        final ok = await confirm(context, 'Fusionner ?',
            'Toutes les opérations de « ${c.name} » passeront dans « ${target.$2} », puis « ${c.name} » sera supprimée.',
            ok: 'Fusionner');
        if (ok) {
          try {
            await repo.mergeCategories(c.id, target.$1!);
          } on ArgumentError catch (e) {
            if (context.mounted) toast(context, '${e.message}');
          }
        }
      case 'delete':
        final target = await _pickTarget(context, ref, 'Où mettre les opérations de « ${c.name} » ?', allowNone: true);
        if (target == null || !context.mounted) return;
        final ok = await confirm(context, 'Supprimer « ${c.name} » ?',
            'Ses opérations iront dans « ${target.$2} ». Ses sous-catégories seront supprimées aussi.',
            ok: 'Supprimer', danger: true);
        if (ok) await repo.deleteCategory(c.id, reassignTo: target.$1);
    }
  }

  /// Renvoie (id, nom) ; id null = « Sans catégorie ».
  Future<(int?, String)?> _pickTarget(BuildContext context, WidgetRef ref, String title, {required bool allowNone}) async {
    final all = ref.read(categoriesProvider).value ?? [];
    final candidates = all
        .where((x) => x.type == c.type && x.id != c.id && x.parentId != c.id && !x.archived)
        .toList();
    return showModalBottomSheet<(int?, String)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c2) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, scroll) => ListView(controller: scroll, children: [
          ListTile(title: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (allowNone)
            ListTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: const Text('Sans catégorie'),
              onTap: () => Navigator.pop(c2, (null, 'Sans catégorie')),
            ),
          for (final x in candidates)
            ListTile(
              leading: IconBadge(icon: iconFor(x.icon), color: Color(x.color), size: 32),
              title: Text(x.parentId == null ? x.name : '   › ${x.name}'),
              onTap: () => Navigator.pop(c2, (x.id, x.name)),
            ),
        ]),
      ),
    );
  }
}
