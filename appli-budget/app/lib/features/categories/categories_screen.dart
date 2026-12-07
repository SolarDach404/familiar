import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/category_repository.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';
import 'category_edit_sheet.dart';

/// Catégories : onglets Dépenses / Revenus, création, sous-catégories, fusion,
/// archivage, suppression avec réaffectation, ordre par glisser-déposer.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Builder(builder: (context) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Catégories'),
              bottom: const TabBar(tabs: [Tab(text: 'Dépenses'), Tab(text: 'Revenus')]),
            ),
            body: const TabBarView(children: [_CategoryTab(TxType.expense), _CategoryTab(TxType.income)]),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => showCategoryEditor(
                context,
                type: DefaultTabController.of(context).index == 0 ? TxType.expense : TxType.income,
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nouvelle catégorie'),
            ),
          );
        }),
      );
}

class _CategoryTab extends ConsumerStatefulWidget {
  const _CategoryTab(this.type);
  final TxType type;
  @override
  ConsumerState<_CategoryTab> createState() => _CategoryTabState();
}

class _CategoryTabState extends ConsumerState<_CategoryTab> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(categoriesProvider).value ?? const <Category>[];
    final budgets = ref.watch(budgetsProvider).value ?? const <int, int>{};
    final main = ref.watch(mainCurrencyProvider);
    final visible = all.where((c) => _showArchived || !c.archived).toList();
    final tree = CategoryRepository.tree(visible, widget.type);
    final archivedCount = all.where((c) => c.type == widget.type && c.archived).length;
    return Column(children: [
      Expanded(
        child: tree.isEmpty
            ? const EmptyState(icon: Icons.category_rounded, text: 'Aucune catégorie. Crée la première avec le bouton +.')
            : ReorderableListView.builder(
                buildDefaultDragHandles: false, // poignée explicite dans chaque ligne
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                itemCount: tree.length,
                onReorderItem: (from, to) {
                  final ids = tree.map((n) => n.category.id).toList();
                  ids.insert(to, ids.removeAt(from));
                  ref.read(categoryRepositoryProvider).reorder(ids);
                },
                itemBuilder: (c, i) {
                  final n = tree[i];
                  return Padding(
                    key: ValueKey(n.category.id),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                      child: Column(children: [
                        _tile(n.category, budgets[n.category.id], main, all, dragIndex: i),
                        for (final child in n.children)
                          Padding(
                            padding: const EdgeInsets.only(left: 28),
                            child: _tile(child, budgets[child.id], main, all),
                          ),
                      ]),
                    ),
                  );
                },
              ),
      ),
      if (archivedCount > 0)
        SwitchListTile(
          title: Text('Afficher les archivées ($archivedCount)'),
          value: _showArchived,
          onChanged: (v) => setState(() => _showArchived = v),
        ),
    ]);
  }

  Widget _tile(Category c, int? budget, String main, List<Category> all, {int? dragIndex}) {
    final t = Theme.of(context);
    return ListTile(
      leading: CategoryAvatar(category: c, size: 38),
      title: Text(c.name, style: c.archived ? TextStyle(color: t.colorScheme.onSurfaceVariant) : null),
      subtitle: budget == null && !c.archived
          ? null
          : Text([if (budget != null) 'Budget ${format(Money(budget, main))}/mois', if (c.archived) 'archivée'].join(' · ')),
      onTap: () => showCategoryEditor(context, type: c.type, category: c),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        PopupMenuButton<String>(
          tooltip: 'Actions',
          onSelected: (a) => _action(a, c, all),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Modifier')),
            if (c.parentId == null) const PopupMenuItem(value: 'sub', child: Text('Ajouter une sous-catégorie')),
            const PopupMenuItem(value: 'merge', child: Text('Fusionner dans…')),
            PopupMenuItem(value: 'archive', child: Text(c.archived ? 'Désarchiver' : 'Archiver')),
            const PopupMenuItem(value: 'delete', child: Text('Supprimer…')),
          ],
        ),
        if (dragIndex != null)
          ReorderableDragStartListener(
            index: dragIndex,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.drag_handle_rounded, semanticLabel: 'Déplacer'),
            ),
          ),
      ]),
    );
  }

  Future<void> _action(String a, Category c, List<Category> all) async {
    final repo = ref.read(categoryRepositoryProvider);
    switch (a) {
      case 'edit':
        await showCategoryEditor(context, type: c.type, category: c);
      case 'sub':
        await showCategoryEditor(context, type: c.type, parentId: c.id);
      case 'archive':
        await repo.setArchived(c.id, !c.archived);
      case 'merge':
        final target = await _pickTarget(
          'Fusionner « ${c.name} » dans…',
          all.where((x) => x.type == c.type && x.id != c.id && x.parentId != c.id).toList(),
          allowNone: false,
        );
        if (target == null || !mounted) return;
        final targetName = all.firstWhere((x) => x.id == target.$1).name;
        if (await confirm(context, 'Fusionner ?', 'Toutes les opérations de « ${c.name} » passeront dans « $targetName ».',
            ok: 'Fusionner')) {
          await repo.merge(c.id, target.$1!);
        }
      case 'delete':
        final children = all.where((x) => x.parentId == c.id).toList();
        final target = await _pickTarget(
          'Supprimer « ${c.name} »${children.isEmpty ? '' : ' et ses ${children.length} sous-catégories'} : '
          'où mettre ses opérations ?',
          all.where((x) => x.type == c.type && x.id != c.id && x.parentId != c.id).toList(),
          allowNone: true,
        );
        if (target == null) return;
        await repo.delete(c.id, reassignTo: target.$1);
        if (mounted) toast(context, 'Catégorie supprimée');
    }
  }

  /// Renvoie (id?) ; `(null)` = Sans catégorie ; `null` = annulé.
  Future<(int?,)?> _pickTarget(String title, List<Category> options, {required bool allowNone}) =>
      showModalBottomSheet<(int?,)>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
            child: ListView(shrinkWrap: true, children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(title, style: Theme.of(c).textTheme.titleMedium)),
              if (allowNone)
                ListTile(
                  leading: const CategoryAvatar(size: 34),
                  title: const Text('Sans catégorie'),
                  onTap: () => Navigator.pop(c, (null,)),
                ),
              for (final o in options)
                ListTile(
                  leading: CategoryAvatar(category: o, size: 34),
                  title: Text(o.parentId == null ? o.name : '   › ${o.name}'),
                  onTap: () => Navigator.pop(c, (o.id,)),
                ),
            ]),
          ),
        ),
      );
}
