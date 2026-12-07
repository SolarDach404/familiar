import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/planning.dart';
import '../../data/providers.dart';
import '../../theme/familiar_theme.dart';
import '../../theme/widgets/glass_card.dart';
import '../categories/category_edit_sheet.dart';
import '../common/widgets.dart';

final _statusProvider = FutureProvider<List<BudgetStatus>>((ref) async {
  ref.watch(periodTransactionsProvider);
  ref.watch(budgetsProvider);
  ref.watch(categoriesProvider);
  final p = Period.around(PeriodKind.month, DateTime.now(), monthStartDay: ref.watch(monthStartDayProvider));
  return ref.watch(planningProvider).budgetStatus(p, ref.watch(mainCurrencyProvider));
});

/// Budgets mensuels par catégorie : barre de progression, alerte à 80 % puis 100 %.
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_statusProvider).value ?? const <BudgetStatus>[];
    final main = ref.watch(mainCurrencyProvider);
    final t = Theme.of(context);
    final ext = context.familiar;
    return Scaffold(
      appBar: AppBar(title: const Text('Budgets du mois')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter un budget'),
      ),
      body: list.isEmpty
          ? const EmptyState(
              icon: Icons.savings_rounded,
              text: 'Aucun budget. Ajoute un budget mensuel à une catégorie : tu seras prévenu à 80 % puis à 100 %.')
          : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
              for (final b in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    onTap: () => showCategoryEditor(context, type: TxType.expense, category: b.category),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        CategoryAvatar(category: b.category, size: 34),
                        const SizedBox(width: 10),
                        Expanded(child: Text(b.category.name, style: t.textTheme.titleMedium)),
                        Text('${(b.ratio * 100).round()} %', style: ext.money(t.textTheme.titleMedium!)),
                      ]),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: b.ratio.clamp(0, 1),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: b.level == 2 ? t.colorScheme.error : (b.level == 1 ? t.colorScheme.tertiary : t.colorScheme.primary),
                        semanticsLabel: 'Budget ${b.category.name}',
                        semanticsValue: '${(b.ratio * 100).round()} %',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${format(Money(b.spent, main))} dépensés sur ${format(Money(b.budget, main))} · '
                        '${b.remaining >= 0 ? 'reste ${format(Money(b.remaining, main))}' : 'dépassé de ${format(Money(-b.remaining, main))}'}',
                        style: ext.money(t.textTheme.bodySmall!).copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                    ]),
                  ),
                ),
            ]),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final cats = (ref.read(categoriesProvider).value ?? const <Category>[])
        .where((c) => c.type == TxType.expense && !c.archived)
        .toList();
    final cat = await showModalBottomSheet<Category>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
          child: ListView(shrinkWrap: true, children: [
            for (final x in cats)
              ListTile(
                leading: CategoryAvatar(category: x, size: 34),
                title: Text(x.parentId == null ? x.name : '   › ${x.name}'),
                onTap: () => Navigator.pop(c, x),
              ),
          ]),
        ),
      ),
    );
    if (cat != null && context.mounted) await showCategoryEditor(context, type: TxType.expense, category: cat);
  }
}
