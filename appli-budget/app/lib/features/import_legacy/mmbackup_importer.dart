import 'package:drift/drift.dart';

import '../../core/money.dart';
import '../../data/database.dart';
import 'legacy_icons.dart';
import 'mmbackup_reader.dart';

/// Résultat d'un import.
class ImportReport {
  int accountsCreated = 0, accountsUpdated = 0;
  int categoriesCreated = 0, categoriesUpdated = 0;
  int transactionsCreated = 0, transactionsUpdated = 0;
  int transfersCreated = 0, transfersUpdated = 0;
  int reminders = 0;
  final skipped = <String>[];

  int get accounts => accountsCreated + accountsUpdated;
  int get categories => categoriesCreated + categoriesUpdated;
  int get transactions => transactionsCreated + transactionsUpdated;
  int get transfers => transfersCreated + transfersUpdated;
}

class ImportBlocked implements Exception {
  ImportBlocked(this.checks);
  final List<BalanceCheck> checks;
  @override
  String toString() => 'Écart de solde : import bloqué.';
}

/// Importe les données lues dans la base, en UNE transaction : tout ou rien.
///
/// - Réimport sans doublon : chaque élément est retrouvé par son `legacyUid` ; ce qui existe déjà
///   n'est PAS modifié (les changements faits depuis dans l'appli sont gardés), seul le nouveau est ajouté.
/// - [categoryNames] : seulement les noms que l'utilisateur a corrigés dans l'aperçu (uid → nom).
/// - [force] : importer malgré un écart de solde (l'utilisateur connaît l'écart).
Future<ImportReport> importMmBackup(
  AppDatabase db,
  MmBackupData data, {
  Map<String, String> categoryNames = const {},
  bool force = false,
}) async {
  if (!data.balancesOk && !force) throw ImportBlocked(data.balanceCheck.where((b) => !b.ok).toList());
  final report = ImportReport();

  await db.transaction(() async {
    // ---------- Comptes ----------
    final accountIds = <String, int>{};
    for (final a in data.accounts) {
      final existing = await (db.select(db.accounts)..where((x) => x.legacyUid.equals(a.uid))).getSingleOrNull();
      final comp = AccountsCompanion(
        name: Value(a.title.trim().isEmpty ? 'Compte' : a.title),
        icon: Value(mapLegacyIcon(a.icon, fallback: 'account_balance_wallet')),
        color: Value(a.color),
        currency: Value(a.currency),
        includeInTotal: Value(!a.ignoreInBalance),
        archived: Value(a.archived),
        favorite: Value(a.favorite),
        position: Value(a.position),
        note: Value(a.comment),
        legacyUid: Value(a.uid),
      );
      if (existing == null) {
        accountIds[a.uid] = await db.into(db.accounts).insert(comp);
        report.accountsCreated++;
      } else {
        // Déjà importé : on garde ce que l'utilisateur a pu changer (nom, icône, inclus dans le total…).
        accountIds[a.uid] = existing.id;
        report.accountsUpdated++;
      }
    }

    // ---------- Catégories ----------
    final categoryIds = <String, int>{};
    for (final c in data.categories) {
      final type = c.type == 'Income' ? TxType.income : TxType.expense;
      final existing = await (db.select(db.categories)..where((x) => x.legacyUid.equals(c.uid))).getSingleOrNull();
      final name = (categoryNames[c.uid] ?? c.displayTitle).trim();
      final comp = CategoriesCompanion(
        name: Value(name.isEmpty ? c.displayTitle : name),
        type: Value(type),
        icon: Value(mapLegacyIcon(c.icon)),
        color: Value(c.color),
        archived: Value(c.archived),
        position: Value(c.position),
        useCount: Value(c.useCount),
        legacyUid: Value(c.uid),
        legacyIconKey: Value(c.icon),
      );
      final int id;
      if (existing == null) {
        id = await db.into(db.categories).insert(comp);
        report.categoriesCreated++;
      } else {
        id = existing.id;
        // Au réimport, on garde ce que l'utilisateur a changé depuis ; seul un nom corrigé
        // dans l'aperçu (présent dans [categoryNames]) est appliqué.
        if (categoryNames.containsKey(c.uid)) {
          await (db.update(db.categories)..where((x) => x.id.equals(id))).write(CategoriesCompanion(name: comp.name));
        }
        report.categoriesUpdated++;
      }
      categoryIds[c.uid] = id;
      if (c.limitAmount > 0) {
        await db.into(db.budgets).insert(BudgetsCompanion.insert(categoryId: id, amount: c.limitAmount),
            onConflict: DoUpdate((_) => BudgetsCompanion(amount: Value(c.limitAmount)), target: [db.budgets.categoryId]));
      }
    }

    // ---------- Opérations ----------
    for (final t in data.transactions) {
      final accountId = accountIds[t.accountUid];
      if (accountId == null) {
        report.skipped.add('Opération ${t.uid} : compte introuvable');
        continue;
      }
      final hasOriginal = t.realCurrency != null && t.realAmount != null;
      final comp = TransactionsCompanion(
        type: Value(t.type == 'Income' ? TxType.income : TxType.expense),
        accountId: Value(accountId),
        categoryId: Value(categoryIds[t.categoryUid]),
        amount: Value(t.amount),
        originalAmount: Value(hasOriginal ? t.realAmount : null),
        originalCurrency: Value(hasOriginal ? t.realCurrency : null),
        day: Value(t.date),
        note: Value(t.comment),
        status: const Value(TxStatus.paid),
        legacyUid: Value(t.uid),
        created: Value(DateTime.tryParse(t.created ?? '') ?? DateTime.now()),
        modified: Value(DateTime.tryParse(t.modified ?? '') ?? DateTime.now()),
      );
      final existing =
          await (db.select(db.transactions)..where((x) => x.legacyUid.equals(t.uid))).getSingleOrNull();
      if (existing == null) {
        await db.into(db.transactions).insert(comp);
        report.transactionsCreated++;
      } else {
        // Déjà importée : laissée telle quelle (catégorie, note ou montant modifiés depuis sont gardés).
        report.transactionsUpdated++;
      }
    }

    // ---------- Virements ----------
    for (final tr in data.transfers) {
      final from = accountIds[tr.fromAccountUid], to = accountIds[tr.toAccountUid];
      if (from == null || to == null) {
        report.skipped.add('Virement ${tr.uid} : compte introuvable');
        continue;
      }
      final comp = TransfersCompanion(
        fromAccountId: Value(from),
        toAccountId: Value(to),
        fromAmount: Value(tr.fromAmount),
        toAmount: Value(tr.toAmount),
        fromCurrency: Value(tr.fromCurrency),
        toCurrency: Value(tr.toCurrency),
        day: Value(tr.date),
        note: Value(tr.comment),
        legacyUid: Value(tr.uid),
      );
      final existing = await (db.select(db.transfers)..where((x) => x.legacyUid.equals(tr.uid))).getSingleOrNull();
      if (existing == null) {
        await db.into(db.transfers).insert(comp);
        report.transfersCreated++;
      } else {
        report.transfersUpdated++; // déjà importé : laissé tel quel
      }
    }

    // ---------- Rappel quotidien ----------
    for (final r in data.reminders) {
      if (r.remindingType == 'reminding' && r.period == 'Day') {
        final parts = (r.time ?? '20:0').split(':');
        final hh = (int.tryParse(parts.first) ?? 20).toString().padLeft(2, '0');
        final mm = (int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0).toString().padLeft(2, '0');
        await _set(db, 'reminder.daily.enabled', r.enabled ? '1' : '0');
        await _set(db, 'reminder.daily.time', '$hh:$mm');
        report.reminders++;
      } else {
        report.skipped.add('Rappel ${r.uid} : format de paiement récurrent inconnu');
      }
    }

    // ---------- Taux, devise principale ----------
    for (final r in data.rates) {
      final v = r['value'];
      if (v == null) continue;
      try {
        final rate = Rate.parse(v is double ? v.toStringAsFixed(8) : '$v');
        await db.into(db.rates).insertOnConflictUpdate(RatesCompanion.insert(
              fromCurrency: r['fromCurrencyCode'] as String,
              toCurrency: r['toCurrencyCode'] as String,
              rateE8: rate.e8,
            ));
      } on FormatException {
        report.skipped.add('Taux ${r['fromCurrencyCode']}→${r['toCurrencyCode']} illisible');
      }
    }
    await _set(db, 'mainCurrency', data.defaultCurrency);
    await _set(db, 'onboarded', '1');
  });
  return report;
}

Future<void> _set(AppDatabase db, String key, String value) =>
    db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
