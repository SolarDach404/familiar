import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:budget/data/database.dart';
import 'package:budget/features/backup/budget_backup.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import '../data/test_db.dart';

const _it = 1000; // PBKDF2 rapide pour les tests

Future<void> fill(AppDatabase db) async {
  final eur = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Compte courant', favorite: const Value(true), note: const Value('Banque « postale »')));
  final usd = await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Voyage 🇺🇸', currency: const Value('USD'), includeInTotal: const Value(false), position: const Value(2),
      legacyUid: const Value('acc-uid-1')));
  final food = await db.into(db.categories).insert(CategoriesCompanion.insert(name: 'Alimentation', type: TxType.expense));
  final resto = await db.into(db.categories).insert(CategoriesCompanion.insert(
      name: 'Restaurant', type: TxType.expense, parentId: Value(food), color: const Value(0xFFFF0000)));
  final salary = await db.into(db.categories).insert(CategoriesCompanion.insert(name: 'Salaire', type: TxType.income));
  final rule = await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
      type: TxType.expense, accountId: eur, categoryId: Value(food), amount: 4500, frequency: Frequency.month,
      startDay: '2025-01-05', mode: RecurringMode.remind, every: const Value(2), lastDoneDay: const Value('2025-03-05')));
  await db.into(db.transactions).insert(TransactionsCompanion.insert(
      type: TxType.income, accountId: eur, categoryId: Value(salary), amount: 250000, day: '2025-01-01',
      created: Value(DateTime(2025, 1, 1, 8, 30, 15)), modified: Value(DateTime(2025, 1, 2, 9))));
  await db.into(db.transactions).insert(TransactionsCompanion.insert(
      type: TxType.expense, accountId: usd, categoryId: Value(resto), amount: 1290, day: '2025-01-03',
      originalAmount: const Value(1200), originalCurrency: const Value('EUR'),
      note: const Value('Dîner « chez Zoë »\nligne 2 ; avec "guillemets" — 日本語 ✓')));
  await db.into(db.transactions).insert(TransactionsCompanion.insert(
      type: TxType.expense, accountId: eur, categoryId: Value(food), amount: 4500, day: '2025-05-05',
      status: const Value(TxStatus.planned), recurringId: Value(rule)));
  await db.into(db.transfers).insert(TransfersCompanion.insert(
      fromAccountId: eur, toAccountId: usd, fromAmount: 10000, toAmount: 10800, fromCurrency: 'EUR',
      toCurrency: 'USD', day: '2025-01-10', note: const Value('Change')));
  await db.into(db.budgets).insert(BudgetsCompanion.insert(categoryId: food, amount: 40000));
  await db.into(db.rates).insert(RatesCompanion.insert(
      fromCurrency: 'USD', toCurrency: 'EUR', rateE8: 92500000, updated: Value(DateTime(2025, 2, 1, 12)),
      source: const Value('ecb')));
  await db.into(db.settings).insert(SettingsCompanion.insert(key: 'mainCurrency', value: 'EUR'));
  await db.into(db.settings).insert(SettingsCompanion.insert(key: 'security.pin', value: 'hash-secret'));
}

Future<Map<String, List<Object?>>> dump(AppDatabase db) async => {
      'accounts': await (db.select(db.accounts)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'categories': await (db.select(db.categories)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'transactions': await (db.select(db.transactions)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'transfers': await (db.select(db.transfers)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'recurring_rules': await (db.select(db.recurringRules)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'budgets': await (db.select(db.budgets)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
      'rates': await (db.select(db.rates)..orderBy([(t) => OrderingTerm.asc(t.fromCurrency)])).get(),
      'settings': await (db.select(db.settings)
            ..where((s) => s.key.like('security.%').not())
            ..orderBy([(t) => OrderingTerm.asc(t.key)]))
          .get(),
    };

Map<String, dynamic> jsonOf(Archive a, String name) => jsonDecode(utf8.decode(a.findFile(name)!.content));

Uint8List rezip(Archive src, String name, List<int> newContent) {
  final out = Archive();
  for (final f in src.files) {
    out.addFile(ArchiveFile.bytes(f.name, f.name == name ? newContent : f.content));
  }
  return ZipEncoder().encodeBytes(out);
}

void main() {
  late AppDatabase src;
  late AppDatabase dst;

  setUp(() async {
    src = memoryDb();
    dst = memoryDb();
    await fill(src);
    // La base cible a déjà des données et son propre PIN.
    await dst.into(dst.accounts).insert(AccountsCompanion.insert(name: 'À écraser'));
    await dst.into(dst.settings).insert(SettingsCompanion.insert(key: 'security.pin', value: 'pin-appareil'));
    await dst.into(dst.settings).insert(SettingsCompanion.insert(key: 'theme', value: 'dark'));
  });
  tearDown(() async {
    await src.close();
    await dst.close();
  });

  test('format : ZIP avec manifest.json et data.json, security.* exclus', () async {
    final bytes = await exportBackup(src, now: DateTime.utc(2025, 6, 1, 10));
    final a = ZipDecoder().decodeBytes(bytes);
    final manifest = jsonOf(a, 'manifest.json');
    final rawData = a.findFile('data.json')!.content;
    expect(manifest['format'], 'budgetbackup');
    expect(manifest['formatVersion'], 1);
    expect(manifest['appVersion'], '1.0.0');
    expect(manifest['schemaVersion'], 2);
    expect(manifest['encrypted'], false);
    expect(manifest['createdAt'], '2025-06-01T10:00:00.000Z');
    expect(manifest['sha256'], crypto.sha256.convert(rawData).toString());

    final data = jsonOf(a, 'data.json');
    expect(data['schemaVersion'], 2);
    final tables = data['tables'] as Map<String, dynamic>;
    expect(tables.keys.toSet(),
        {'accounts', 'categories', 'transactions', 'transfers', 'recurring_rules', 'budgets', 'rates', 'settings'});
    expect((tables['settings'] as List).map((s) => s['key']), ['mainCurrency']);
    expect(utf8.decode(rawData), isNot(contains('hash-secret')));
    final tx = (tables['transactions'] as List).first as Map<String, dynamic>;
    expect(tx['type'], 1); // enum = index entier
    expect(tx['created'], isA<String>());
    expect(DateTime.parse(tx['created'] as String).isAtSameMomentAs(DateTime(2025, 1, 1, 8, 30, 15)), true);
  });

  test('aller-retour sans mot de passe : toutes les tables identiques', () async {
    final bytes = await exportBackup(src);
    final preview = await readBackup(bytes);
    expect(preview.encrypted, false);
    expect(preview.shaOk, true);
    expect(preview.schemaVersion, 2);
    expect(preview.counts, {
      'accounts': 2, 'categories': 3, 'recurring_rules': 1, 'transactions': 3,
      'transfers': 1, 'budgets': 1, 'rates': 1, 'settings': 1,
    });

    await restoreBackup(dst, preview);
    final a = await dump(src), b = await dump(dst);
    for (final t in a.keys) {
      expect(b[t], a[t], reason: 'table $t');
    }
    // Le PIN de l'appareil est conservé, celui de la sauvegarde n'existe pas.
    final pins = await (dst.select(dst.settings)..where((s) => s.key.equals('security.pin'))).get();
    expect(pins.single.value, 'pin-appareil');
    // Les réglages non sécurité de la cible sont remplacés.
    expect(await (dst.select(dst.settings)..where((s) => s.key.equals('theme'))).get(), isEmpty);
    // Les ids sont conservés : on peut encore ajouter des lignes.
    final newId = await dst.into(dst.accounts).insert(AccountsCompanion.insert(name: 'Nouveau'));
    expect(newId, 3);
  });

  test('aller-retour avec mot de passe', () async {
    final bytes = await exportBackup(src, password: 'mot de passe ✓', iterations: _it);
    final a = ZipDecoder().decodeBytes(bytes);
    expect(a.findFile('data.json'), isNull);
    expect(a.findFile('data.json.enc'), isNotNull);
    final m = jsonOf(a, 'manifest.json');
    expect(m['encrypted'], true);
    final kdf = m['kdf'] as Map<String, dynamic>;
    expect(kdf['iterations'], _it);
    expect(base64.decode(kdf['salt'] as String), hasLength(16));
    expect(base64.decode(kdf['nonce'] as String), hasLength(12));
    expect(isEncryptedBackup(bytes), true);

    final preview = await readBackup(bytes, password: 'mot de passe ✓');
    expect(preview.encrypted, true);
    await restoreBackup(dst, preview);
    final x = await dump(src), y = await dump(dst);
    for (final t in x.keys) {
      expect(y[t], x[t], reason: 'table $t');
    }
  });

  test('mot de passe faux ou absent → BackupFormatException', () async {
    final bytes = await exportBackup(src, password: 'secret', iterations: _it);
    await expectLater(readBackup(bytes, password: 'autre'),
        throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', contains('Mot de passe incorrect'))));
    await expectLater(readBackup(bytes), throwsA(isA<BackupFormatException>()));
  });

  test('données modifiées → empreinte SHA-256 invalide', () async {
    final bytes = await exportBackup(src);
    final a = ZipDecoder().decodeBytes(bytes);
    final text = utf8.decode(a.findFile('data.json')!.content).replaceFirst('250000', '999999');
    await expectLater(readBackup(rezip(a, 'data.json', utf8.encode(text))),
        throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', contains('SHA-256'))));
  });

  test('fichier chiffré altéré → erreur', () async {
    final bytes = await exportBackup(src, password: 'secret', iterations: _it);
    final a = ZipDecoder().decodeBytes(bytes);
    final enc = Uint8List.fromList(a.findFile('data.json.enc')!.content);
    enc[20] ^= 0xFF;
    await expectLater(readBackup(rezip(a, 'data.json.enc', enc), password: 'secret'),
        throwsA(isA<BackupFormatException>()));
  });

  test('pas un ZIP / schéma plus récent → erreur claire', () async {
    await expectLater(readBackup(Uint8List.fromList(utf8.encode('bonjour'))),
        throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', contains('illisible'))));

    final bytes = await exportBackup(src);
    final a = ZipDecoder().decodeBytes(bytes);
    final m = jsonOf(a, 'manifest.json')..['schemaVersion'] = 3;
    await expectLater(readBackup(rezip(a, 'manifest.json', utf8.encode(jsonEncode(m)))),
        throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', contains('plus récent'))));
  });

  test('sauvegarde de sécurité avant restauration', () async {
    final dir = await Directory.systemTemp.createTemp('budget_test');
    addTearDown(() => dir.delete(recursive: true));
    final f = await safetyBackupBeforeRestore(dst, dir, now: DateTime(2025, 3, 4, 5, 6, 7));
    expect(f.path, endsWith('avant-restauration-20250304-050607.budgetbackup'));
    final preview = await readBackup(await f.readAsBytes());
    expect(preview.counts['accounts'], 1);
    expect(dir.listSync().whereType<File>().map((e) => e.path).where((p) => p.endsWith('.tmp')), isEmpty);
  });
}
