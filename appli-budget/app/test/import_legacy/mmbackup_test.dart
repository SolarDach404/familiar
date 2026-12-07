import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:budget/data/category_repository.dart';
import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/features/import_legacy/mmbackup_importer.dart';
import 'package:budget/features/import_legacy/mmbackup_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/test_db.dart';

/// Les résultats Dart doivent être EXACTEMENT ceux du lecteur Python de référence
/// (`tool/mmbackup_reader.py`), enregistrés dans `test/fixtures/fake_v35.expected.json`.
void main() {
  final fixture = File('test/fixtures/fake_v35.mmbackup');
  final expected = jsonDecode(File('test/fixtures/fake_v35.expected.json').readAsStringSync()) as Map<String, dynamic>;
  late MmBackupData data;

  setUpAll(() async {
    data = await readMmBackup(fixture.readAsBytesSync());
  });

  group('lecture (mêmes résultats que le lecteur Python)', () {
    test('compteurs', () {
      expect(data.dbUserVersion, expected['source']['dbUserVersion']);
      expect(data.defaultCurrency, expected['defaultCurrency']);
      expect(data.accounts.length, (expected['accounts'] as List).length);
      expect(data.categories.length, (expected['categories'] as List).length);
      expect(data.transactions.length, (expected['transactions'] as List).length);
      expect(data.transfers.length, (expected['transfers'] as List).length);
      expect(data.reminders.length, (expected['reminders'] as List).length);
      expect(data.rates.length, (expected['rates'] as List).length);
    });

    test('opérations : compte, catégorie, montant, date, note', () {
      final exp = expected['transactions'] as List;
      for (var i = 0; i < exp.length; i++) {
        final e = exp[i] as Map, t = data.transactions[i];
        expect(t.uid, e['uid']);
        expect(t.accountUid, e['accountUid'], reason: t.uid);
        expect(t.categoryUid, e['categoryUid'], reason: t.uid);
        expect(t.amount, e['amountInAccountCurrency']);
        expect(t.date, e['date']);
        expect(t.comment, e['comment']);
      }
      expect(data.uncategorized, exp.where((e) => (e as Map)['categoryUid'] == null).length);
    });

    test('virements (toAmount NULL = montant envoyé)', () {
      final exp = expected['transfers'] as List;
      for (var i = 0; i < exp.length; i++) {
        final e = exp[i] as Map, t = data.transfers[i];
        expect(t.uid, e['uid']);
        expect(t.fromAccountUid, e['fromAccountUid']);
        expect(t.toAccountUid, e['toAccountUid']);
        expect(t.fromAmount, e['fromAmount']);
        expect(t.toAmount, e['toAmount']);
        expect(t.toCurrency, e['toCurrencyCode']);
      }
    });

    test('catégories : noms par défaut et budgets', () {
      final exp = expected['categories'] as List;
      for (var i = 0; i < exp.length; i++) {
        final e = exp[i] as Map, c = data.categories[i];
        expect(c.uid, e['uid']);
        expect(c.isDefault, e['isDefault']);
        expect(c.displayTitle, e['displayTitle']);
        expect(c.limitAmount, e['limitAmount']);
      }
    });

    test('contrôle des soldes identique', () {
      final exp = expected['balanceCheck'] as List;
      for (var i = 0; i < exp.length; i++) {
        final e = exp[i] as Map, b = data.balanceCheck[i];
        expect(b.accountUid, e['accountUid']);
        expect(b.computed, e['computed']);
        expect(b.stored, e['stored']);
        expect(b.ok, e['ok']);
      }
      expect(data.balancesOk, isTrue);
    });

    test('le fichier source n\'est pas modifié', () async {
      final before = fixture.readAsBytesSync();
      await readMmBackup(before);
      expect(fixture.readAsBytesSync(), before);
    });
  });

  group('fichiers invalides', () {
    test('pas un ZIP', () {
      expect(readMmBackup(Uint8List.fromList(utf8.encode('pas un zip'))), throwsA(isA<BackupError>()));
    });

    test('ZIP sans MyFinance.db', () {
      final a = Archive()..addFile(ArchiveFile.string('autre.txt', 'x'));
      expect(readMmBackup(ZipEncoder().encodeBytes(a)), throwsA(isA<BackupError>()));
    });

    test('base corrompue', () {
      final a = Archive()
        ..addFile(ArchiveFile.bytes('MyFinance.db', List.filled(4096, 7)))
        ..addFile(ArchiveFile.string('backup_meta', '{"version":1}'));
      final bytes = Uint8List.fromList([...List.filled(8, 8), ...ZipEncoder().encodeBytes(a)]);
      expect(readMmBackup(bytes), throwsA(isA<BackupError>()));
    });
  });

  group('import dans la base', () {
    late AppDatabase db;
    setUp(() => db = memoryDb());
    tearDown(() => db.close());

    test('tout est importé et les soldes correspondent', () async {
      final r = await importMmBackup(db, data);
      expect(r.accountsCreated, 3);
      expect(r.categoriesCreated, 3);
      expect(r.transactionsCreated, 5);
      expect(r.transfersCreated, 2);
      final repo = Repository(db);
      final accs = await repo.accounts();
      final bals = await repo.balances();
      for (final b in data.balanceCheck) {
        final acc = accs.firstWhere((a) => a.legacyUid == b.accountUid);
        expect(bals[acc.id], b.stored, reason: acc.name);
      }
      final livret = accs.firstWhere((a) => a.legacyUid == 'acc-livret');
      expect(livret.includeInTotal, isFalse);
      final cats = await CategoryRepository(db).all();
      expect(cats.firstWhere((c) => c.legacyUid == 'cat-courses').name, 'Courses');
      expect(cats.firstWhere((c) => c.legacyUid == 'cat-courses').icon, 'shopping_cart');
      final budgets = await CategoryRepository(db).budgets();
      expect(budgets[cats.firstWhere((c) => c.legacyUid == 'cat-repas').id], 15000);
      final txs = await repo.transactions(const TxFilter());
      expect(txs.where((v) => v.category == null).length, 1);
      expect(txs.firstWhere((v) => v.tx.legacyUid == 't2').tx.note, contains('\n'));
      expect((await repo.rate('EUR', 'USD'))!.toString(), '1.08');
    });

    test('réimport sans doublons', () async {
      await importMmBackup(db, data);
      final r2 = await importMmBackup(db, data);
      expect(r2.transactionsCreated, 0);
      expect(r2.transactionsUpdated, 5);
      expect((await db.select(db.transactions).get()).length, 5);
      expect((await db.select(db.accounts).get()).length, 3);
      expect((await db.select(db.categories).get()).length, 3);
      expect((await db.select(db.transfers).get()).length, 2);
    });

    test('réimport : les modifications faites dans l\'appli sont gardées', () async {
      await importMmBackup(db, data);
      final cat = await (db.select(db.categories)..where((x) => x.legacyUid.equals('cat-courses'))).getSingle();
      await (db.update(db.categories)..where((x) => x.id.equals(cat.id))).write(const CategoriesCompanion(name: Value('Mes courses')));
      final tx = await (db.select(db.transactions)..where((x) => x.legacyUid.equals('t2'))).getSingle();
      await (db.update(db.transactions)..where((x) => x.id.equals(tx.id))).write(const TransactionsCompanion(note: Value('modifiée')));
      await importMmBackup(db, data);
      expect((await (db.select(db.categories)..where((x) => x.id.equals(cat.id))).getSingle()).name, 'Mes courses');
      expect((await (db.select(db.transactions)..where((x) => x.id.equals(tx.id))).getSingle()).note, 'modifiée');
      expect((await db.select(db.transactions).get()).length, 5);
    });

    test('noms corrigés dans l\'aperçu', () async {
      await importMmBackup(db, data, categoryNames: {'cat-courses': 'Supermarché'});
      final c = await (db.select(db.categories)..where((x) => x.legacyUid.equals('cat-courses'))).getSingle();
      expect(c.name, 'Supermarché');
    });

    test('écart de solde : bloqué, sauf si forcé', () async {
      final bad = MmBackupData(
        dbUserVersion: 35,
        meta: const {},
        defaultCurrency: 'EUR',
        accounts: data.accounts,
        categories: data.categories,
        transactions: data.transactions,
        transfers: data.transfers,
        reminders: const [],
        rates: const [],
        balanceCheck: [BalanceCheck('main', 'Compte courant', 100, 999)],
        warnings: const [],
      );
      expect(importMmBackup(db, bad), throwsA(isA<ImportBlocked>()));
      expect((await db.select(db.transactions).get()), isEmpty);
      final r = await importMmBackup(db, bad, force: true);
      expect(r.transactionsCreated, 5);
    });

    test('tout ou rien : une erreur annule tout', () async {
      final broken = MmBackupData(
        dbUserVersion: 35,
        meta: const {},
        defaultCurrency: 'EUR',
        accounts: data.accounts,
        categories: data.categories,
        transactions: data.transactions,
        transfers: data.transfers,
        reminders: const [],
        rates: const [
          {'fromCurrencyCode': null, 'toCurrencyCode': 'USD', 'value': 1.0},
        ],
        balanceCheck: data.balanceCheck,
        warnings: const [],
      );
      await expectLater(importMmBackup(db, broken), throwsA(anything));
      expect(await db.select(db.accounts).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);
    });
  });

  test('vraie sauvegarde (seulement si présente en local, jamais dans Git)', () async {
    final real = File(Platform.environment['REAL_MMBACKUP'] ?? '/nonexistent');
    if (!real.existsSync()) {
      markTestSkipped('REAL_MMBACKUP non défini : test avec la vraie sauvegarde ignoré');
      return;
    }
    final d = await readMmBackup(real.readAsBytesSync());
    expect(d.accounts.length, 3);
    expect(d.categories.length, 21);
    expect(d.transactions.length, 156);
    expect(d.transfers.length, 18);
    expect(d.reminders.length, 1);
    expect(d.uncategorized, 9);
    expect(d.balancesOk, isTrue);
    expect(d.balanceCheck.map((b) => b.computed).toSet(), {1186, 70000, 2150});
  });
}
