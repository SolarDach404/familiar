import 'dart:math';

import 'package:drift/drift.dart';

import 'db.dart';
import 'templates.dart';

/// Données INVENTÉES pour la démo web et les captures d'écran.
/// Jamais utilisées dans l'appli Android.
Future<void> seedDemo(AppDatabase db) async {
  await seedTemplates(db);
  await db.putSetting('mainCurrency', 'EUR');
  await db.putSetting('onboarded', '1');
  final courant = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Compte courant', currency: 'EUR', icon: const Value('cards'), color: const Value(0xFFE9C98B), favorite: const Value(true)));
  final livret = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Livret', currency: 'EUR', icon: const Value('savings'), color: const Value(0xFF7CE0B0), includeInTotal: const Value(false), position: const Value(1)));
  final cash = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Espèces', currency: 'EUR', icon: const Value('cash'), color: const Value(0xFF7FB8FF), position: const Value(2)));
  final voyage = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Voyage', currency: 'USD', icon: const Value('plane'), color: const Value(0xFFD3A6FF), position: const Value(3)));
  await db.into(db.rates).insert(RatesCompanion.insert(
      fromCurrency: 'EUR', toCurrency: 'USD', rateMicros: 1080000, updated: DateTime.now()));

  final cats = {for (final c in await db.select(db.categories).get()) c.name: c.id};
  Future<void> tx(TxType t, int acc, String? cat, int cents, DateTime d, [String note = '', TxStatus st = TxStatus.paid]) =>
      db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: t, accountId: acc, categoryId: Value(cat == null ? null : cats[cat]), amount: cents, date: d, note: Value(note), status: Value(st)));

  final now = DateTime.now();
  final rnd = Random(42);
  // Retrait d'espèces au début de chaque mois (sinon solde « Espèces » négatif).
  for (var m = 2; m >= 0; m--) {
    await db.into(db.transfers).insert(TransfersCompanion.insert(
        fromAccountId: courant, toAccountId: cash, fromAmount: 8000, toAmount: 8000, fromCurrency: 'EUR', toCurrency: 'EUR',
        date: DateTime(now.year, now.month - m, 1)));
  }
  for (var m = 2; m >= 0; m--) {
    DateTime day(int d) => DateTime(now.year, now.month - m, d);
    final lim = m == 0 ? now.day : 28;
    await tx(TxType.income, courant, 'Salaire', 185000, day(1), 'Salaire');
    if (lim >= 3) await tx(TxType.expense, courant, 'Loyer', 62000, day(3), 'Loyer');
    if (lim >= 5) await tx(TxType.expense, courant, 'Énergie', 5400, day(5), 'Électricité');
    if (lim >= 6) await tx(TxType.expense, courant, 'Internet & téléphone', 2999, day(6), 'Box + mobile');
    if (lim >= 8) await tx(TxType.expense, courant, 'Abonnements', 1399, day(8), 'Musique');
    for (var i = 0; i < 14; i++) {
      final d = 1 + rnd.nextInt(lim);
      final pick = rnd.nextInt(10);
      final (cat, base, note) = switch (pick) {
        0 || 1 || 2 => ('Supermarché', 2500, 'Courses'),
        3 => ('Café & restaurant', 1400, 'Midi'),
        4 => ('Carburant', 5500, 'Plein'),
        5 => ('Pharmacie', 900, ''),
        6 => ('Sorties', 2200, 'Cinéma'),
        7 => ('Vêtements', 3900, ''),
        8 => ('Marché', 1800, 'Marché du samedi'),
        _ => ('Transports en commun', 1700, 'Tram'),
      };
      await tx(TxType.expense, pick == 3 ? cash : courant, cat, base + rnd.nextInt(base), day(d), note);
    }
    await db.into(db.transfers).insert(TransfersCompanion.insert(
        fromAccountId: courant, toAccountId: livret, fromAmount: 15000, toAmount: 15000, fromCurrency: 'EUR', toCurrency: 'EUR', date: day(2)));
  }
  await db.into(db.transfers).insert(TransfersCompanion.insert(
      fromAccountId: courant, toAccountId: voyage, fromAmount: 30000, toAmount: 32400, fromCurrency: 'EUR', toCurrency: 'USD',
      date: DateTime(now.year, now.month, 1)));
  await tx(TxType.expense, voyage, 'Café & restaurant', 4250, DateTime(now.year, now.month, 1), 'Diner NYC');
  await tx(TxType.expense, courant, 'Cadeaux', 4500, DateTime(now.year, now.month, now.day + 5), 'Anniversaire', TxStatus.planned);

  Future<void> budget(String name, int cents) => (db.update(db.categories)..where((c) => c.name.equals(name)))
      .write(CategoriesCompanion(monthlyBudget: Value(cents)));
  await budget('Courses', 40000);
  await budget('Café & restaurant', 8000);
  await budget('Loisirs', 6000);
  await budget('Transport', 12000);

  await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
      type: TxType.expense, accountId: courant, categoryId: Value(cats['Loyer']), amount: 62000, note: const Value('Loyer'),
      frequency: Frequency.month, startDate: DateTime(now.year, now.month + 1, 3), mode: RecurringMode.auto,
      nextDate: DateTime(now.year, now.month + 1, 3)));
  await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
      type: TxType.expense, accountId: courant, categoryId: Value(cats['Abonnements']), amount: 1399, note: const Value('Musique'),
      frequency: Frequency.month, startDate: DateTime(now.year, now.month + 1, 8), mode: RecurringMode.remind,
      nextDate: DateTime(now.year, now.month + 1, 8)));
}
