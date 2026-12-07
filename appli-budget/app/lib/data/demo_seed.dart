import 'package:drift/drift.dart';

import '../core/dates.dart';
import 'category_repository.dart';
import 'database.dart';
import 'repository.dart';

/// Données INVENTÉES pour la démo web (captures d'écran). Jamais utilisé sur Android.
Future<void> seedDemo(AppDatabase db) async {
  final repo = Repository(db);
  final cats = CategoryRepository(db);
  await cats.seedDefaults();
  final all = await cats.all();
  int cat(String name, TxType t) => all.firstWhere((c) => c.name == name && c.type == t).id;

  final courant = await repo.addAccount(AccountsCompanion.insert(name: 'Compte courant', favorite: const Value(true)));
  final livret = await repo.addAccount(AccountsCompanion.insert(name: 'Livret', icon: const Value('savings')));
  final especes = await repo.addAccount(AccountsCompanion.insert(name: 'Espèces', icon: const Value('payments')));

  final t0 = today();
  final start = DateTime(t0.year, t0.month - 1, 1);
  Future<void> add(TxType type, int acc, String c, int cents, DateTime d, [String note = '']) => repo.addTransaction(
      TransactionsCompanion.insert(type: type, accountId: acc, categoryId: Value(cat(c, type)), amount: cents, day: dayKey(d), note: Value(note)));

  await repo.addTransaction(TransactionsCompanion.insert(
      type: TxType.income, accountId: courant, amount: 84000, day: dayKey(start), note: const Value('Solde de départ')));
  await repo.addTransaction(TransactionsCompanion.insert(
      type: TxType.income, accountId: livret, amount: 250000, day: dayKey(start), note: const Value('Solde de départ')));
  await repo.addTransaction(TransactionsCompanion.insert(
      type: TxType.income, accountId: especes, amount: 20000, day: dayKey(start), note: const Value('Solde de départ')));

  for (var m = 0; m < 2; m++) {
    final base = DateTime(start.year, start.month + m, 1);
    final last = m == 1 ? t0.day : 28;
    DateTime d(int day) => DateTime(base.year, base.month, day.clamp(1, last));
    await add(TxType.income, courant, 'Salaire', 214500, d(1), 'Salaire');
    await add(TxType.expense, courant, 'Logement', 68000, d(3), 'Loyer');
    await add(TxType.expense, courant, 'Factures', 4599, d(5), 'Électricité');
    await add(TxType.expense, courant, 'Factures', 1999, d(6), 'Téléphone');
    for (var w = 0; w < 4; w++) {
      await add(TxType.expense, courant, 'Courses', 5240 + w * 731 + m * 377, d(2 + w * 7));
      await add(TxType.expense, especes, 'Café & restaurant', 1250 + w * 330, d(4 + w * 7), 'Midi');
      await add(TxType.expense, courant, 'Transport', 1690 + w * 120, d(5 + w * 6));
    }
    await add(TxType.expense, courant, 'Loisirs', 3200 + m * 900, d(12), 'Cinéma');
    await add(TxType.expense, courant, 'Santé', 2500, d(15), 'Pharmacie');
    await add(TxType.expense, courant, 'Achats', 7999 - m * 2000, d(18));
    await add(TxType.expense, courant, 'Sport', 2990, d(10), 'Salle');
  }
  final accs = {for (final a in await repo.accounts()) a.id: a};
  await repo.addTransfer(from: accs[courant]!, to: accs[livret]!, fromAmount: 20000, day: dayKey(DateTime(t0.year, t0.month, 2)), note: 'Épargne');
  await cats.setBudget(cat('Courses', TxType.expense), 30000);
  await cats.setBudget(cat('Café & restaurant', TxType.expense), 6000);
  await cats.setBudget(cat('Loisirs', TxType.expense), 5000);
  await repo.setSetting('onboarded', '1');
  await repo.setSetting('mainCurrency', 'EUR');
}
