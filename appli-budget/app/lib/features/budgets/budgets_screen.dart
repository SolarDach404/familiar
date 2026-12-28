import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../data/repo.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';

class BudgetStatus {
  BudgetStatus(this.category, this.budget, this.spent);
  final Category category;
  final int budget;
  final int spent;
  double get ratio => budget == 0 ? 0 : spent / budget;

  /// 0 = ok, 1 = alerte (≥ 80 %), 2 = dépassé (≥ 100 %).
  int get level => ratio >= 1 ? 2 : ratio >= 0.8 ? 1 : 0;
}

/// État des budgets sur le mois (personnalisé) contenant [ref].
Future<List<BudgetStatus>> budgetStatuses(Repo repo, DateTime ref) async {
  final msd = await repo.monthStartDay();
  final p = Period.containing(PeriodKind.month, ref, monthStartDay: msd);
  final cats = await repo.categories(type: TxType.expense);
  final withBudget = cats.where((c) => (c.monthlyBudget ?? 0) > 0).toList();
  if (withBudget.isEmpty) return [];
  final topTotals = {for (final t in await repo.totalsByCategory(p, TxType.expense)) t.category?.id: t.total};
  final detail = {for (final t in await repo.totalsByCategory(p, TxType.expense, rollUp: false)) t.category?.id: t.total};
  return [
    for (final c in withBudget)
      BudgetStatus(c, c.monthlyBudget!, c.parentId == null ? (topTotals[c.id] ?? 0) : (detail[c.id] ?? 0)),
  ]..sort((a, b) => b.ratio.compareTo(a.ratio));
}

/// Total des budgets. Une sous-catégorie dont la catégorie a déjà un budget y
/// est comprise : elle n'est pas comptée deux fois.
(int budget, int spent) budgetTotals(List<BudgetStatus> list) {
  final ids = {for (final b in list) b.category.id};
  final counted = list.where((b) => !ids.contains(b.category.parentId));
  return (
    counted.fold(0, (a, b) => a + b.budget),
    counted.fold(0, (a, b) => a + b.spent),
  );
}

/// Message d'alerte après un ajout, si un seuil est atteint le mois de [date].
Future<String?> budgetAlertFor(Repo repo, int? categoryId, {DateTime? date}) async {
  if (categoryId == null) return null;
  final cat = await repo.category(categoryId);
  if (cat == null) return null;
  final ids = {cat.id, ?cat.parentId};
  final cur = await repo.mainCurrency();
  for (final st in await budgetStatuses(repo, date ?? DateTime.now())) {
    if (!ids.contains(st.category.id) || st.level == 0) continue;
    final pct = (st.ratio * 100).round();
    return st.level == 2
        ? 'Budget « ${st.category.name} » dépassé : $pct % (${formatMoney(st.spent, cur)} / ${formatMoney(st.budget, cur)})'
        : 'Attention : budget « ${st.category.name} » utilisé à $pct %';
  }
  return null;
}

final budgetsProvider = FutureProvider<List<BudgetStatus>>((ref) {
  ref.watch(dbTickProvider);
  return budgetStatuses(ref.watch(repoProvider), DateTime.now());
});

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final list = ref.watch(budgetsProvider).value ?? [];
    final cur = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final (totalB, totalS) = budgetTotals(list);
    return AppPage(
      title: 'Budgets du mois',
      fab: FloatingActionButton.extended(
        onPressed: () => _setBudget(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter un budget'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (list.isEmpty)
            const GlassCard(child: EmptyState('Aucun budget. Fixe un plafond mensuel pour une catégorie.', icon: Icons.savings_rounded))
          else ...[
            GlassCard(
              hero: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TOTAL DES BUDGETS', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 6),
                Row(children: [
                  AmountText(totalS, cur, style: Theme.of(context).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w800)),
                  Text('  / ${formatMoney(totalB, cur)}', style: TextStyle(color: s.mute)),
                ]),
                const SizedBox(height: 10),
                _Bar(ratio: totalB == 0 ? 0 : totalS / totalB),
              ]),
            ),
            const SizedBox(height: 12),
            for (final b in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  tint: b.level == 2 ? s.danger : null,
                  onTap: () => _setBudget(context, ref, b.category),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      IconBadge(icon: iconFor(b.category.icon), color: Color(b.category.color), size: 34),
                      const SizedBox(width: 10),
                      Expanded(child: Text(b.category.name, style: Theme.of(context).textTheme.titleMedium)),
                      if (b.level > 0)
                        Icon(b.level == 2 ? Icons.error_rounded : Icons.warning_amber_rounded,
                            color: b.level == 2 ? s.danger : s.accent, semanticLabel: b.level == 2 ? 'Dépassé' : 'Alerte'),
                    ]),
                    const SizedBox(height: 10),
                    _Bar(ratio: b.ratio),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('${(b.ratio * 100).round()} %', style: TextStyle(color: s.mute)),
                      const Spacer(),
                      Text(
                        b.spent <= b.budget
                            ? 'reste ${formatMoney(b.budget - b.spent, cur)}'
                            : 'dépassé de ${formatMoney(b.spent - b.budget, cur)}',
                        style: TextStyle(color: b.level == 2 ? s.danger : s.mute),
                      ),
                    ]),
                  ]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _setBudget(BuildContext context, WidgetRef ref, [Category? existing]) async {
    var cat = existing;
    if (cat == null) {
      final cats = (ref.read(categoriesProvider).value ?? []).where((c) => c.type == TxType.expense && !c.archived).toList();
      cat = await showModalBottomSheet<Category>(
        context: context,
        showDragHandle: true,
        builder: (c) => ListView(children: [
          for (final x in cats)
            ListTile(
              leading: IconBadge(icon: iconFor(x.icon), color: Color(x.color), size: 32),
              title: Text(x.parentId == null ? x.name : '  › ${x.name}'),
              onTap: () => Navigator.pop(c, x),
            ),
        ]),
      );
    }
    if (cat == null || !context.mounted) return;
    final ctl = TextEditingController(text: cat.monthlyBudget == null ? '' : centsToInput(cat.monthlyBudget!));
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Budget « ${cat!.name} »'),
        content: AmountField(controller: ctl, label: 'Plafond mensuel'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text('Retirer')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('OK')),
        ],
      ),
    );
    if (r == null) return;
    final v = parseCents(r);
    await ref.read(repoProvider).updateCategory(cat.id, CategoriesCompanion(monthlyBudget: Value(v == null || v <= 0 ? null : v)));
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.ratio});
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final color = ratio >= 1 ? s.danger : ratio >= 0.8 ? s.accent : s.ok;
    return Semantics(
      value: '${(ratio * 100).round()} %',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: ratio.clamp(0, 1), minHeight: 10, color: color),
      ),
    );
  }
}
