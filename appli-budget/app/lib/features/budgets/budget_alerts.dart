import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/kv_store.dart';
import '../../data/providers.dart';
import '../recurring/notifications.dart';

/// Après une dépense : alerte locale si le budget de la catégorie (ou de sa catégorie parente)
/// passe 80 % puis 100 %. Une seule alerte par seuil et par période.
Future<void> checkBudgetAlert(WidgetRef ref, int categoryId) async {
  final period = Period.around(PeriodKind.month, DateTime.now(), monthStartDay: ref.read(monthStartDayProvider));
  final statuses = await ref.read(planningProvider).budgetStatus(period, ref.read(mainCurrencyProvider));
  final cat = await ref.read(categoryRepositoryProvider).byId(categoryId);
  final kv = ref.read(keyValueStoreProvider);
  for (final s in statuses) {
    if (s.category.id != categoryId && s.category.id != cat.parentId) continue;
    if (s.level == 0) continue;
    final key = 'budget.alert.${s.category.id}.${period.startKey}';
    final already = kv.getInt(key);
    if (already >= s.level) continue;
    await kv.setInt(key, s.level);
    final pct = (s.ratio * 100).round();
    await Notifications.instance.show(
      Notifications.budgetBase + s.category.id,
      s.level == 2 ? 'Budget dépassé' : 'Budget presque atteint',
      '${s.category.name} : $pct % du budget du mois.',
    );
  }
}
