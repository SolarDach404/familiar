import 'dart:io';

import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:budget/features/import_legacy/importer.dart';
import 'package:budget/features/import_legacy/legacy_opener.dart';
import 'package:budget/features/import_legacy/mmbackup_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

void main() {
  late AppDatabase db;
  late LegacyBackup b;
  setUp(() {
    db = memoryDb();
    b = readBackup(File('test/fixtures/fake_v35.mmbackup').readAsBytesSync(),
        openLegacyDb);
  });
  tearDown(() => db.close());

  test('import complet : soldes identiques au contrôle', () async {
    final r = await importBackup(db, b);
    expect(r.accounts, 3);
    expect(r.categories, 3);
    expect(r.transactions, 5);
    expect(r.transfers, 2);
    final bal = await Repo(db).balances(includeArchived: true);
    expect({for (final x in bal) x.account.legacyUid: x.balance},
        {'main': 73660, 'acc-livret': 30000, 'acc-usd': 8800});
    final usd = bal.firstWhere((x) => x.account.legacyUid == 'acc-usd');
    expect(usd.account.currency, 'USD');
    expect(usd.account.includeInTotal, isFalse);
    expect(await db.getSetting('mainCurrency'), 'EUR');
    expect(await db.getSetting('dailyReminder'), isNull,
        reason: 'le faux rappel est un paiement récurrent : non importé');
    expect(r.skippedReminders, 1);
  });

  test('réimport : aucun doublon, noms corrigés appliqués', () async {
    await importBackup(db, b);
    await importBackup(db, b, names: {'cat-courses': 'Supermarché'});
    expect((await db.select(db.transactions).get()).length, 5);
    expect((await db.select(db.accounts).get()).length, 3);
    expect((await db.select(db.transfers).get()).length, 2);
    final cats = await db.select(db.categories).get();
    expect(cats.length, 3);
    expect(cats.firstWhere((c) => c.legacyUid == 'cat-courses').name, 'Supermarché');
    expect(cats.firstWhere((c) => c.legacyUid == 'cat-repas').monthlyBudget, 15000);
  });

  test('opération sans catégorie conservée sans catégorie', () async {
    await importBackup(db, b);
    final t5 = await (db.select(db.transactions)
          ..where((t) => t.legacyUid.equals('t5')))
        .getSingle();
    expect(t5.categoryId, isNull);
    expect(t5.note, 'Sans catégorie');
    final t2 = await (db.select(db.transactions)
          ..where((t) => t.legacyUid.equals('t2')))
        .getSingle();
    expect(t2.note, 'Supermarché\n+ boulangerie');
    expect(t2.date, DateTime(2025, 1, 3));
  });

  test('écart de solde : bloqué sauf forçage', () async {
    final bad = LegacyBackup(
      dbUserVersion: 35,
      meta: const {},
      defaultCurrency: 'EUR',
      accounts: b.accounts,
      categories: b.categories,
      transactions: b.transactions,
      transfers: b.transfers,
      reminders: b.reminders,
      rates: b.rates,
      balanceCheck: [BalanceCheck('main', 'x', 1, 2)],
      warnings: const [],
    );
    expect(() => importBackup(db, bad), throwsStateError);
    expect((await db.select(db.accounts).get()), isEmpty);
    final r = await importBackup(db, bad, force: true);
    expect(r.accounts, 3);
  });

  test('tout ou rien : une erreur annule tout', () async {
    // Devise invalide (longueur ≠ 3) → contrainte en échec au 1er compte.
    final broken = LegacyBackup(
      dbUserVersion: 35,
      meta: const {},
      defaultCurrency: 'EUR',
      accounts: [
        b.accounts.first,
        LegacyAccount({...b.accounts.last.row, 'currencyCode': 'EUROS'}),
      ],
      categories: b.categories,
      transactions: b.transactions,
      transfers: b.transfers,
      reminders: const [],
      rates: const [],
      balanceCheck: const [],
      warnings: const [],
    );
    await expectLater(importBackup(db, broken), throwsA(anything));
    expect(await db.select(db.accounts).get(), isEmpty);
    expect(await db.getSetting('mainCurrency'), isNull);
  });
}
