import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:budget/features/backup/backup_service.dart';
import 'package:budget/features/budgets/budgets_screen.dart';
import 'package:budget/features/import_csv/csv_parser.dart';
import 'package:budget/features/import_legacy/mmbackup_reader.dart';
import 'package:budget/features/recurring/engine.dart';
import 'package:budget/features/sync/site_export.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

/// Bugs corrigés dans la 1.3, et format envoyé au second cerveau.
void main() {
  late AppDatabase db;
  late Repo repo;
  setUp(() {
    db = memoryDb();
    repo = Repo(db);
  });
  tearDown(() => db.close());

  Future<int> account(String name, {bool favorite = false, bool archived = false}) => repo.saveAccount(
      AccountsCompanion.insert(name: name, currency: 'EUR', favorite: Value(favorite), archived: Value(archived)));
  Future<int> transfer(int from, int to, int cents, {String note = '', DateTime? date}) =>
      db.into(db.transfers).insert(TransfersCompanion.insert(
          fromAccountId: from,
          toAccountId: to,
          fromAmount: cents,
          toAmount: cents,
          fromCurrency: 'EUR',
          toCurrency: 'EUR',
          date: date ?? DateTime(2026, 12, 1),
          note: Value(note)));
  Future<int> rule(int accountId, {required DateTime start, DateTime? next, Frequency f = Frequency.month, DateTime? end}) =>
      db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
          type: TxType.expense,
          accountId: accountId,
          amount: 1000,
          frequency: f,
          startDate: start,
          endDate: Value(end),
          nextDate: next ?? start,
          mode: RecurringMode.auto));

  test('virements : par compte, texte, montant, du plus récent au plus ancien', () async {
    final a = await account('Courant'), b = await account('Livret A'), c = await account('Espèces');
    final t1 = await transfer(a, b, 1000), t2 = await transfer(a, b, 2000, note: 'Épargne'), t3 = await transfer(c, a, 3000);
    Future<List<int>> ids({Set<int>? acc, String? text, int? min}) async =>
        [for (final v in await repo.transfers(accountIds: acc, text: text, minAmount: min)) v.transfer.id];
    expect(await ids(), [t3, t2, t1]);
    expect(await ids(acc: {b}), [t2, t1]);
    expect(await ids(text: 'EPARGNE'), [t2]);
    expect(await ids(text: 'livret'), [t2, t1]);
    expect(await ids(min: 2500), [t3]);
    final v = (await repo.transfers(id: t1)).single;
    expect((v.signedFor({a}), v.signedFor({b}), v.signedFor({a, b}), v.signedFor({})), (-1000, 1000, null, null));
  });

  test('recherche : accents, majuscules, jokers et catégorie parente', () async {
    final a = await account('Courant');
    final food = await repo.createCategory(name: 'Épicerie', type: TxType.expense);
    final sub = await repo.createCategory(name: 'Bio', type: TxType.expense, parentId: food);
    await repo.saveTransaction(TransactionsCompanion.insert(
        type: TxType.expense, accountId: a, amount: 1, date: DateTime(2026), categoryId: Value(sub), note: const Value('100% ÉTÉ')));
    await repo.saveTransaction(TransactionsCompanion.insert(type: TxType.expense, accountId: a, amount: 1, date: DateTime(2026), note: const Value('autre')));
    Future<int> count(String text) async => (await repo.transactions(text: text)).length;
    expect(await count('été'), 1);
    expect(await count('epicerie'), 1);
    expect(await count('%'), 1);
    expect(await count('courant'), 2);
  });

  test('supprimer une récurrence déjà utilisée garde ses opérations', () async {
    final a = await account('Courant');
    final r = await rule(a, start: DateTime(2026, 11, 5));
    await processDueRecurring(db, now: DateTime(2026, 12, 10));
    final before = await repo.transactions();
    expect(before, isNotEmpty);
    await repo.deleteRule(r);
    expect(await db.select(db.recurringRules).get(), isEmpty);
    final after = await repo.transactions();
    expect(after.length, before.length);
    expect(after.every((v) => v.tx.recurringId == null), isTrue);
  });

  test('un seul compte favori', () async {
    await account('A', favorite: true);
    final b = await account('B', favorite: true);
    expect([for (final x in await db.select(db.accounts).get()) if (x.favorite) x.id], [b]);
  });

  test('un nouveau taux remplace celui de sens inverse', () async {
    await repo.setRate('USD', 'EUR', 900000);
    await repo.setRate('EUR', 'USD', 2000000);
    final t = await repo.rateTable();
    expect(t.rate('EUR', 'USD'), 2000000);
    expect(t.rate('USD', 'EUR'), 500000);
  });

  test('budget d\'une sous-catégorie sans budget parent compté, sans doublon', () async {
    final p1 = await repo.createCategory(name: 'P1', type: TxType.expense);
    final p2 = await repo.createCategory(name: 'P2', type: TxType.expense);
    final s1 = await repo.createCategory(name: 'S1', type: TxType.expense, parentId: p1);
    final s2 = await repo.createCategory(name: 'S2', type: TxType.expense, parentId: p2);
    for (final (id, b) in [(p1, 10000), (s1, 4000), (s2, 500)]) {
      await repo.updateCategory(id, CategoriesCompanion(monthlyBudget: Value(b)));
    }
    expect(budgetTotals(await budgetStatuses(repo, DateTime(2026, 12, 5))).$1, 10500);
  });

  test('CSV d\'Excel français : accents lisibles', () {
    expect(decodeCsv(latin1.encode('Dépôt;été')), 'Dépôt;été');
    expect(decodeCsv([0x80]), '€');
    expect(decodeCsv(utf8.encode('Dépôt €')), 'Dépôt €');
  });

  group('sauvegarde', () {
    test('réglages du téléphone : ni exportés, ni remplacés', () async {
      await db.putSetting('pinHash', 'ici');
      await db.putSetting('security.sync.code', 'cle');
      await db.putSetting('mainCurrency', 'EUR');
      final p = await readBackupFile(await buildBackup(db));
      expect(jsonEncode(p.data), allOf(isNot(contains('pinHash')), isNot(contains('security.sync')), contains('mainCurrency')));

      // Ancienne sauvegarde qui contient encore un code PIN.
      (p.data['settings'] as List).add({'key': 'pinHash', 'value': 'ailleurs'});
      await db.putSetting('temporaire', 'x');
      await restoreData(db, p.data);
      expect(await db.getSetting('pinHash'), 'ici');
      expect(await db.getSetting('security.sync.code'), 'cle');
      expect(await db.getSetting('temporaire'), isNull);
    });

    test('mauvais fichiers : toujours un message clair', () async {
      List<int> zip(Map<String, String> files) {
        final a = Archive();
        files.forEach((n, c) => a.addFile(ArchiveFile.string(n, c)));
        return ZipEncoder().encodeBytes(a);
      }

      Future<void> fails(List<int> b, String part) => expectLater(
          readBackupFile(Uint8List.fromList(b)), throwsA(isA<BackupException>().having((e) => e.message, 'message', contains(part))));
      await fails(zip({'manifest.json': 'pas du json'}), 'abîmée');
      await fails(zip({'manifest.json': '[]'}), 'abîmée');
      await fails(zip({'MyFinance.db': ''}), 'ancienne appli');
      await fails(zip({'manifest.json': '{"format":"budgetbackup","formatVersion":1,"createdAt":"x"}', 'data.json': '{}'}), 'Mon budget');
      // Le cas de départ : une sauvegarde de Budget dans l'import de l'ancienne appli.
      expect(() => extractBackup(Uint8List.fromList(zip({'manifest.json': '{}'}))),
          throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', contains('Restaurer'))));
    });
  });

  Map<String, dynamic> tables(List<int> body) =>
      (jsonDecode(utf8.decode(ZipDecoder().decodeBytes(body).findFile('data.json')!.content)) as Map)['tables'] as Map<String, dynamic>;

  test('envoi au site : format attendu, sans secret', () async {
    final a = await account('Courant'), b = await account('Livret');
    final cat = await repo.createCategory(name: 'Courses', type: TxType.expense);
    await repo.updateCategory(cat, const CategoriesCompanion(monthlyBudget: Value(20000)));
    await repo.saveTransaction(TransactionsCompanion.insert(
        type: TxType.expense, accountId: a, amount: 1250, date: DateTime(2026, 12, 3), categoryId: Value(cat)));
    await transfer(a, b, 5000);
    await db.putSetting('mainCurrency', 'EUR');
    await db.putSetting('pinHash', 'secret');
    await db.putSetting('security.sync.code', 'secret');
    final t = tables(await buildSiteExport(db));
    expect((t['transactions'] as List).single, containsPair('day', '2026-12-03'));
    expect((t['transfers'] as List).single, allOf(containsPair('fromAccountId', a), containsPair('toAccountId', b), containsPair('toAmount', 5000)));
    expect(t['budgets'], [{'categoryId': cat, 'amount': 20000}]);
    expect(t['settings'], [{'key': 'mainCurrency', 'value': 'EUR'}]);
    expect(jsonEncode(t), isNot(contains('secret')));
  });

  test('envoi au site : la prochaine échéance est la bonne', () async {
    final a = await account('Courant');
    // « Tous les 31 » : la date de début est gardée.
    await rule(a, start: DateTime(2026, 1, 31), next: DateTime(2026, 2, 28));
    // Fréquence changée depuis : on repart de la prochaine échéance.
    await rule(a, start: DateTime(2026, 1, 31), next: DateTime(2026, 2, 10));
    final r = tables(await buildSiteExport(db))['recurring_rules'] as List;
    expect([for (final x in r) (x['startDay'], x['lastDoneDay'])], [('2026-01-31', '2026-02-27'), ('2026-02-10', '2026-02-09')]);
  });

  // Vraie sauvegarde, hors du dépôt : REAL_BUDGETBACKUP=/chemin flutter test test/v13_test.dart
  final real = Platform.environment['REAL_BUDGETBACKUP'];
  test('vraie sauvegarde : tout revient à l\'identique (facultatif)', () async {
    final p = await readBackupFile(await File(real!).readAsBytes());
    await restoreData(db, p.data);
    final again = await readBackupFile(await buildBackup(db));
    for (final name in p.data.keys.where((k) => k != 'settings' && p.data[k] is List)) {
      String norm(Object? rows) => jsonEncode(([for (final r in rows as List) jsonEncode(r)])..sort());
      expect(norm(again.data[name]) == norm(p.data[name]), isTrue, reason: 'table $name');
    }
    expect((await repo.transfers()).length, p.counts['transfers']);
    expect((await repo.transactions()).length, p.counts['transactions']);
    // Soldes recalculés à la main depuis le fichier.
    final want = <int, int>{};
    void add(int id, int v) => want[id] = (want[id] ?? 0) + v;
    for (final t in p.data['transactions'] as List) {
      if (t['status'] == 0) add(t['accountId'] as int, (t['type'] == 0 ? -1 : 1) * (t['amount'] as int));
    }
    for (final t in p.data['transfers'] as List) {
      add(t['fromAccountId'] as int, -(t['fromAmount'] as int));
      add(t['toAccountId'] as int, t['toAmount'] as int);
    }
    for (final b in await repo.balances(includeArchived: true)) {
      expect(b.balance == (want[b.account.id] ?? 0), isTrue, reason: 'solde du compte ${b.account.id}');
    }
    final out = Platform.environment['SITE_EXPORT'];
    if (out != null) {
      await File(out).writeAsBytes(await buildSiteExport(db));
      await File('$out.soldes').writeAsString(jsonEncode({for (final b in await repo.balances(includeArchived: true)) '${b.account.id}': b.balance}));
    }
  }, skip: real == null ? 'REAL_BUDGETBACKUP non défini' : false);
}
