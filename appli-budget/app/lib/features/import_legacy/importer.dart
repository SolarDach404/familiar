import 'package:drift/drift.dart';

import '../../core/money.dart';
import '../../data/db.dart';
import '../../theme/icon_catalog.dart';
import 'mmbackup_reader.dart';

class ImportResult {
  ImportResult({
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.transfers,
    required this.reminders,
    required this.skippedReminders,
  });
  final int accounts;
  final int categories;
  final int transactions;
  final int transfers;
  final int reminders;
  final int skippedReminders;
}

/// Écrit une sauvegarde lue dans la base, EN UNE SEULE TRANSACTION.
/// Réimport sans doublon : chaque élément est retrouvé par son `legacyUid`.
///
/// [names] : noms de catégories corrigés dans l'aperçu (uid → nom).
/// [iconMap] : correspondance icône ancienne appli → icône Material.
Future<ImportResult> importBackup(
  AppDatabase db,
  LegacyBackup b, {
  Map<String, String> names = const {},
  Map<String, String> iconMap = const {},
  bool force = false,
}) {
  if (!b.balancesOk && !force) {
    throw StateError('Écart de solde : import bloqué (forcer pour continuer).');
  }
  String icon(String legacy) {
    final k = iconMap[legacy] ?? legacy;
    return allIcons.containsKey(k) ? k : 'category';
  }

  return db.transaction(() async {
    await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(
        key: 'mainCurrency', value: b.defaultCurrency));

    // ---- Comptes ----
    final accIds = <String, int>{};
    final accCurrency = <String, String>{};
    for (final a in b.accounts) {
      final c = AccountsCompanion(
        name: Value(a.title.isEmpty ? 'Compte' : a.title),
        icon: Value(icon(a.icon)),
        color: Value(a.color & 0xFFFFFFFF),
        currency: Value(a.currency),
        includeInTotal: Value(!a.ignoreInBalance),
        archived: Value(a.archived),
        favorite: Value(a.favorite),
        position: Value(a.position),
        note: Value(a.comment),
        legacyUid: Value(a.uid),
      );
      accIds[a.uid] = await _upsert(db, db.accounts, db.accounts.legacyUid,
          db.accounts.id, a.uid, c);
      accCurrency[a.uid] = a.currency;
    }

    // ---- Catégories ----
    final catIds = <String, int>{};
    for (final c in b.categories) {
      final comp = CategoriesCompanion(
        name: Value((names[c.uid] ?? c.displayTitle).trim()),
        type: Value(c.type == 'Income' ? TxType.income : TxType.expense),
        icon: Value(icon(c.icon)),
        color: Value(c.color & 0xFFFFFFFF),
        monthlyBudget: Value(c.limitAmount > 0 ? c.limitAmount : null),
        archived: Value(c.archived),
        position: Value(c.position),
        legacyUid: Value(c.uid),
        legacyIconKey: Value(c.icon),
      );
      catIds[c.uid] = await _upsert(db, db.categories, db.categories.legacyUid,
          db.categories.id, c.uid, comp);
    }

    // ---- Opérations ----
    var nTx = 0;
    for (final t in b.transactions) {
      final acc = accIds[t.accountUid];
      if (acc == null) continue; // sans compte : signalé dans les avertissements
      final created = DateTime.tryParse(t.created ?? '')?.toLocal();
      final modified = DateTime.tryParse(t.modified ?? '')?.toLocal();
      final hasOriginal = t.realCurrency != null && t.realAmount != null;
      final comp = TransactionsCompanion(
        type: Value(t.type == 'Income' ? TxType.income : TxType.expense),
        accountId: Value(acc),
        categoryId: Value(catIds[t.categoryUid]),
        amount: Value(t.amount.abs()),
        originalAmount: Value(hasOriginal ? t.realAmount!.abs() : null),
        originalCurrency: Value(hasOriginal ? t.realCurrency : null),
        date: Value(_parseDate(t.date)),
        note: Value(t.comment),
        status: const Value(TxStatus.paid),
        legacyUid: Value(t.uid),
        created: Value(created ?? DateTime.now()),
        modified: Value(modified ?? DateTime.now()),
      );
      await _upsert(db, db.transactions, db.transactions.legacyUid,
          db.transactions.id, t.uid, comp);
      nTx++;
    }

    // ---- Virements ----
    var nTr = 0;
    for (final tr in b.transfers) {
      final from = accIds[tr.fromAccountUid], to = accIds[tr.toAccountUid];
      if (from == null || to == null) continue;
      final comp = TransfersCompanion(
        fromAccountId: Value(from),
        toAccountId: Value(to),
        fromAmount: Value(tr.fromAmount),
        toAmount: Value(tr.toAmount),
        fromCurrency: Value(tr.fromCurrency),
        toCurrency: Value(tr.toCurrency),
        date: Value(_parseDate(tr.date)),
        note: Value(tr.comment),
        legacyUid: Value(tr.uid),
      );
      await _upsert(db, db.transfers, db.transfers.legacyUid, db.transfers.id,
          tr.uid, comp);
      nTr++;
    }

    // ---- Taux ----
    for (final r in b.rates) {
      final v = r['value'];
      final from = r['fromCurrencyCode'] as String?;
      final to = r['toCurrencyCode'] as String?;
      if (v is! num || from == null || to == null) continue;
      await db.into(db.rates).insertOnConflictUpdate(RatesCompanion.insert(
            fromCurrency: from,
            toCurrency: to,
            // Seule conversion depuis un nombre à virgule : à la frontière.
            rateMicros: (v * rateScale).round(),
            updated: DateTime.now(),
          ));
    }

    // ---- Rappels ----
    // Seul le rappel quotidien est connu ; les paiements récurrents de
    // l'ancienne appli ont un format non confirmé : ils ne sont pas importés.
    var nRem = 0, skipped = 0;
    for (final r in b.reminders) {
      if (r.remindingType == 'reminding' && r.period == 'Day') {
        final parts = (r.time ?? '20:0').split(':');
        final h = int.tryParse(parts.first) ?? 20;
        final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
        await db.putSetting('dailyReminder',
            '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}');
        await db.putSetting('dailyReminderOn', r.enabled ? '1' : '0');
        nRem++;
      } else {
        skipped++;
      }
    }
    await db.putSetting('legacyImportedAt', DateTime.now().toIso8601String());

    return ImportResult(
      accounts: accIds.length,
      categories: catIds.length,
      transactions: nTx,
      transfers: nTr,
      reminders: nRem,
      skippedReminders: skipped,
    );
  });
}

DateTime _parseDate(String ymd) {
  final p = ymd.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Insère ou met à jour la ligne qui porte ce legacyUid. Renvoie son id.
Future<int> _upsert<T extends Table, D>(
  AppDatabase db,
  TableInfo<T, D> table,
  GeneratedColumn<String> legacyCol,
  GeneratedColumn<int> idCol,
  String uid,
  Insertable<D> companion,
) async {
  final existing = await (db.selectOnly(table)
        ..addColumns([idCol])
        ..where(legacyCol.equals(uid)))
      .getSingleOrNull();
  final id = existing?.read(idCol);
  if (id != null) {
    await (db.update(table)..where((_) => idCol.equals(id))).write(companion);
    return id;
  }
  return db.into(table).insert(companion);
}
