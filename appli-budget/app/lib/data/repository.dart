import 'package:drift/drift.dart';

import '../core/dates.dart';
import '../core/money.dart';
import 'database.dart';

/// Filtres de recherche d'opérations.
class TxFilter {
  const TxFilter({
    this.text,
    this.minCents,
    this.maxCents,
    this.categoryIds,
    this.accountIds,
    this.fromDay,
    this.toDay,
    this.status,
    this.type,
  });

  final String? text;
  final int? minCents;
  final int? maxCents;
  final Set<int>? categoryIds;
  final Set<int>? accountIds;
  final String? fromDay;
  final String? toDay;
  final TxStatus? status;
  final TxType? type;
}

/// Opération avec son compte et sa catégorie (pour l'affichage).
class TxView {
  const TxView(this.tx, this.account, this.category);
  final Txn tx;
  final Account account;
  final Category? category;
}

/// Accès aux données « métier » : comptes, opérations, virements, soldes.
/// Les écrans passent par ici (ou par `CategoryRepository`), jamais par SQL brut.
class Repository {
  Repository(this.db);
  final AppDatabase db;

  // ---------- Réglages ----------
  Future<Map<String, String>> loadSettings() async =>
      {for (final s in await db.select(db.settings).get()) s.key: s.value};

  Future<void> setSetting(String key, String? value) async {
    if (value == null) {
      await (db.delete(db.settings)..where((s) => s.key.equals(key))).go();
    } else {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
    }
  }

  // ---------- Comptes ----------
  Stream<List<Account>> watchAccounts({bool includeArchived = false}) {
    final q = db.select(db.accounts)
      ..orderBy([(a) => OrderingTerm.asc(a.position), (a) => OrderingTerm.asc(a.id)]);
    if (!includeArchived) q.where((a) => a.archived.equals(false));
    return q.watch();
  }

  Future<List<Account>> accounts({bool includeArchived = true}) {
    final q = db.select(db.accounts)..orderBy([(a) => OrderingTerm.asc(a.position)]);
    if (!includeArchived) q.where((a) => a.archived.equals(false));
    return q.get();
  }

  Future<int> addAccount(AccountsCompanion a) => db.into(db.accounts).insert(a);

  Future<void> updateAccount(Account a) => db.update(db.accounts).replace(a);

  Future<void> setAccountArchived(int id, bool archived) =>
      (db.update(db.accounts)..where((a) => a.id.equals(id))).write(AccountsCompanion(archived: Value(archived)));

  /// Supprime un compte seulement s'il n'a aucune opération ni virement.
  Future<bool> deleteAccountIfEmpty(int id) => db.transaction(() async {
        final n = await db.customSelect(
          'SELECT (SELECT COUNT(*) FROM transactions WHERE account_id = ?1) + '
          '(SELECT COUNT(*) FROM transfers WHERE from_account_id = ?1 OR to_account_id = ?1) AS n',
          variables: [Variable.withInt(id)],
        ).getSingle();
        if (n.read<int>('n') > 0) return false;
        await (db.delete(db.recurringRules)..where((r) => r.accountId.equals(id))).go();
        await (db.delete(db.accounts)..where((a) => a.id.equals(id))).go();
        return true;
      });

  /// Soldes réels (opérations payées + virements), en centimes dans la devise de chaque compte.
  /// [upToDay] : solde à la fin de ce jour (inclus). Par défaut : tout.
  Future<Map<int, int>> balances({String? upToDay, bool includePlanned = false}) async {
    final rows = await db.customSelect(
      'SELECT a.id AS id, '
      ' COALESCE((SELECT SUM(CASE WHEN t.type = 1 THEN t.amount ELSE -t.amount END) FROM transactions t '
      '   WHERE t.account_id = a.id AND (?1 OR t.status = 0) AND (?2 IS NULL OR t.day <= ?2)), 0) '
      ' + COALESCE((SELECT SUM(r.to_amount) FROM transfers r WHERE r.to_account_id = a.id AND (?2 IS NULL OR r.day <= ?2)), 0) '
      ' - COALESCE((SELECT SUM(r.from_amount) FROM transfers r WHERE r.from_account_id = a.id AND (?2 IS NULL OR r.day <= ?2)), 0) '
      ' AS bal FROM accounts a',
      variables: [Variable.withBool(includePlanned), Variable(upToDay)],
      readsFrom: {db.accounts, db.transactions, db.transfers},
    ).get();
    return {for (final r in rows) r.read<int>('id'): r.read<int>('bal')};
  }

  Stream<Map<int, int>> watchBalances() => db
      .customSelect('SELECT 1', readsFrom: {db.accounts, db.transactions, db.transfers})
      .watch()
      .asyncMap((_) => balances());

  /// Total des comptes inclus et non archivés, converti dans [mainCurrency].
  Future<Money> total(String mainCurrency, {Map<int, int>? balancesById}) async {
    final bals = balancesById ?? await balances();
    var sum = 0;
    for (final a in await accounts(includeArchived: false)) {
      if (!a.includeInTotal) continue;
      final cents = bals[a.id] ?? 0;
      sum += a.currency == mainCurrency ? cents : (await rate(a.currency, mainCurrency) ?? Rate.one).apply(cents);
    }
    return Money(sum, mainCurrency);
  }

  // ---------- Taux ----------
  Future<Rate?> rate(String from, String to) async {
    if (from == to) return Rate.one;
    final direct = await (db.select(db.rates)
          ..where((r) => r.fromCurrency.equals(from) & r.toCurrency.equals(to)))
        .getSingleOrNull();
    if (direct != null) return Rate(direct.rateE8);
    final inv = await (db.select(db.rates)
          ..where((r) => r.fromCurrency.equals(to) & r.toCurrency.equals(from)))
        .getSingleOrNull();
    return inv == null ? null : Rate(inv.rateE8).inverse();
  }

  Future<void> setRate(String from, String to, Rate rate, {String source = 'manual'}) =>
      db.into(db.rates).insertOnConflictUpdate(RatesCompanion.insert(
            fromCurrency: from,
            toCurrency: to,
            rateE8: rate.e8,
            source: Value(source),
            updated: Value(DateTime.now()),
          ));

  Stream<List<RateRow>> watchRates() => db.select(db.rates).watch();

  Future<void> deleteRate(String from, String to) =>
      (db.delete(db.rates)..where((r) => r.fromCurrency.equals(from) & r.toCurrency.equals(to))).go();

  // ---------- Opérations ----------
  Future<int> addTransaction(TransactionsCompanion t) => db.transaction(() async {
        final id = await db.into(db.transactions).insert(t);
        final cat = t.categoryId.present ? t.categoryId.value : null;
        if (cat != null) {
          await db.customStatement('UPDATE categories SET use_count = use_count + 1 WHERE id = ?', [cat]);
        }
        return id;
      });

  Future<void> updateTransaction(Txn t) =>
      db.update(db.transactions).replace(t.copyWith(modified: DateTime.now()));

  Future<void> deleteTransaction(int id) => (db.delete(db.transactions)..where((t) => t.id.equals(id))).go();

  Future<void> markPaid(int id, {String? day}) =>
      (db.update(db.transactions)..where((t) => t.id.equals(id))).write(TransactionsCompanion(
        status: const Value(TxStatus.paid),
        day: day == null ? const Value.absent() : Value(day),
        modified: Value(DateTime.now()),
      ));

  Stream<List<TxView>> watchTransactions(TxFilter f) {
    final q = db.select(db.transactions).join([
      innerJoin(db.accounts, db.accounts.id.equalsExp(db.transactions.accountId)),
      leftOuterJoin(db.categories, db.categories.id.equalsExp(db.transactions.categoryId)),
    ]);
    final t = db.transactions;
    Expression<bool> w = const Constant(true);
    if (f.fromDay != null) w = w & t.day.isBiggerOrEqualValue(f.fromDay!);
    if (f.toDay != null) w = w & t.day.isSmallerOrEqualValue(f.toDay!);
    if (f.status != null) w = w & t.status.equalsValue(f.status);
    if (f.type != null) w = w & t.type.equalsValue(f.type);
    if (f.minCents != null) w = w & t.amount.isBiggerOrEqualValue(f.minCents!);
    if (f.maxCents != null) w = w & t.amount.isSmallerOrEqualValue(f.maxCents!);
    if (f.accountIds != null && f.accountIds!.isNotEmpty) w = w & t.accountId.isIn(f.accountIds!);
    if (f.categoryIds != null && f.categoryIds!.isNotEmpty) {
      // Une catégorie inclut ses sous-catégories.
      w = w & (t.categoryId.isIn(f.categoryIds!) | db.categories.parentId.isIn(f.categoryIds!));
    }
    final text = f.text?.trim();
    if (text != null && text.isNotEmpty) {
      // % et _ tapés par l'utilisateur sont cherchés tels quels (échappés avec \).
      final like = '%${text.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      w = w &
          (t.note.like(like, escapeChar: r'\') |
              db.categories.name.like(like, escapeChar: r'\') |
              db.accounts.name.like(like, escapeChar: r'\'));
    }
    q
      ..where(w)
      ..orderBy([OrderingTerm.desc(t.day), OrderingTerm.desc(t.id)]);
    return q.watch().map((rows) => [
          for (final r in rows)
            TxView(r.readTable(db.transactions), r.readTable(db.accounts), r.readTableOrNull(db.categories)),
        ]);
  }

  Future<List<TxView>> transactions(TxFilter f) => watchTransactions(f).first;

  // ---------- Virements ----------
  Future<int> addTransfer({
    required Account from,
    required Account to,
    required int fromAmount,
    int? toAmount,
    required String day,
    String note = '',
  }) {
    if (from.id == to.id) throw ArgumentError('Même compte');
    if (fromAmount <= 0) throw ArgumentError('Montant invalide');
    return db.into(db.transfers).insert(TransfersCompanion.insert(
          fromAccountId: from.id,
          toAccountId: to.id,
          fromAmount: fromAmount,
          toAmount: toAmount ?? fromAmount,
          fromCurrency: from.currency,
          toCurrency: to.currency,
          day: day,
          note: Value(note),
        ));
  }

  Future<void> deleteTransfer(int id) => (db.delete(db.transfers)..where((t) => t.id.equals(id))).go();

  Stream<List<Transfer>> watchTransfers({String? fromDay, String? toDay}) {
    final q = db.select(db.transfers)..orderBy([(t) => OrderingTerm.desc(t.day)]);
    if (fromDay != null) q.where((t) => t.day.isBiggerOrEqualValue(fromDay));
    if (toDay != null) q.where((t) => t.day.isSmallerOrEqualValue(toDay));
    return q.watch();
  }

  // ---------- Courbe du solde ----------
  /// Solde total (comptes inclus, devise principale) à la fin de chaque jour de [p].
  Future<List<(DateTime, int)>> balanceCurve(Period p, String mainCurrency) async {
    final accs = {for (final a in await accounts()) a.id: a};
    final start = await balances(upToDay: dayKey(addDays(p.start, -1)));
    final txs = await transactions(TxFilter(fromDay: p.startKey, toDay: p.endKey, status: TxStatus.paid));
    final trs = await watchTransfers(fromDay: p.startKey, toDay: p.endKey).first;
    final perDay = <String, Map<int, int>>{};
    for (final v in txs) {
      final m = perDay.putIfAbsent(v.tx.day, () => {});
      m[v.tx.accountId] = (m[v.tx.accountId] ?? 0) + (v.tx.type == TxType.income ? v.tx.amount : -v.tx.amount);
    }
    for (final t in trs) {
      final m = perDay.putIfAbsent(t.day, () => {});
      m[t.fromAccountId] = (m[t.fromAccountId] ?? 0) - t.fromAmount;
      m[t.toAccountId] = (m[t.toAccountId] ?? 0) + t.toAmount;
    }
    final rates = <String, Rate>{};
    for (final a in accs.values) {
      if (a.currency != mainCurrency) rates[a.currency] = await rate(a.currency, mainCurrency) ?? Rate.one;
    }
    int totalOf(Map<int, int> b) {
      var s = 0;
      b.forEach((id, c) {
        final a = accs[id];
        if (a == null || !a.includeInTotal || a.archived) return;
        s += a.currency == mainCurrency ? c : rates[a.currency]!.apply(c);
      });
      return s;
    }

    final running = Map<int, int>.from(start);
    final out = <(DateTime, int)>[];
    for (var d = p.start; !d.isAfter(p.end); d = addDays(d, 1)) {
      perDay[dayKey(d)]?.forEach((id, c) => running[id] = (running[id] ?? 0) + c);
      out.add((d, totalOf(running)));
    }
    return out;
  }
}
