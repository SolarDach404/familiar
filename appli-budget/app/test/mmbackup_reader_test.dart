import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/features/import_legacy/legacy_opener.dart';
import 'package:budget/features/import_legacy/mmbackup_reader.dart';
import 'package:flutter_test/flutter_test.dart';

const fixture = 'test/fixtures/fake_v35.mmbackup';

void main() {
  late LegacyBackup b;
  setUpAll(() {
    b = readBackup(File(fixture).readAsBytesSync(), openLegacyDb);
  });

  test('compte les éléments comme le lecteur Python', () async {
    final out = '${Directory.systemTemp.createTempSync('ref').path}/out.json';
    final r = await Process.run(
        'python3', ['-I', 'tool/mmbackup_reader.py', fixture, '--json', out]);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    final py = jsonDecode(File(out).readAsStringSync()) as Map<String, dynamic>;
    File(out).deleteSync();

    expect(b.dbUserVersion, py['source']['dbUserVersion']);
    expect(b.defaultCurrency, py['defaultCurrency']);
    expect(b.accounts.map((a) => a.uid).toList(),
        (py['accounts'] as List).map((a) => a['uid']).toList());
    expect(b.categories.map((c) => [c.uid, c.displayTitle, c.isDefault]).toList(),
        (py['categories'] as List)
            .map((c) => [c['uid'], c['displayTitle'], c['isDefault']])
            .toList());
    expect(
        b.transactions.map((t) => [t.uid, t.accountUid, t.categoryUid, t.amount]).toList(),
        (py['transactions'] as List)
            .map((t) => [t['uid'], t['accountUid'], t['categoryUid'], t['amountInAccountCurrency']])
            .toList());
    expect(
        b.transfers
            .map((t) => [t.uid, t.fromAccountUid, t.toAccountUid, t.fromAmount, t.toAmount, t.toCurrency])
            .toList(),
        (py['transfers'] as List)
            .map((t) => [t['uid'], t['fromAccountUid'], t['toAccountUid'], t['fromAmount'], t['toAmount'], t['toCurrencyCode']])
            .toList());
    expect(b.balanceCheck.map((c) => [c.accountUid, c.computed, c.stored, c.ok]).toList(),
        (py['balanceCheck'] as List)
            .map((c) => [c['accountUid'], c['computed'], c['stored'], c['ok']])
            .toList());
    expect(b.reminders.length, (py['reminders'] as List).length);
    expect(b.warnings, py['warnings']);
  });

  test('cas limites de la fausse sauvegarde', () {
    expect(b.accounts.length, 3);
    expect(b.categories.length, 3);
    expect(b.transactions.length, 5, reason: 'opération supprimée ignorée');
    expect(b.transfers.length, 2);
    expect(b.uncategorizedCount, 1);
    final t6 = b.transactions.firstWhere((t) => t.uid == 't6');
    expect(t6.categoryUid, 'cat-repas', reason: 'lien annulé ignoré');
    final tr1 = b.transfers.firstWhere((t) => t.uid == 'tr1');
    expect(tr1.toAmount, tr1.fromAmount, reason: 'toAmount NULL = fromAmount');
    expect(b.categories.firstWhere((c) => c.uid == 'cat-courses').displayTitle,
        'Courses');
    expect(b.balancesOk, isTrue);
    expect(b.balanceCheck.map((c) => c.computed), [73660, 30000, 8800]);
  });

  test("pas un ZIP → erreur claire", () {
    expect(() => readBackup(Uint8List.fromList(utf8.encode('bonjour')), openLegacyDb),
        throwsA(isA<BackupFormatException>()));
  });

  test('ZIP sans MyFinance.db → erreur claire', () {
    final z = Archive()..addFile(ArchiveFile.string('autre.txt', 'x'));
    final bytes = Uint8List.fromList([...List.filled(8, 8), ...ZipEncoder().encode(z)]);
    expect(() => readBackup(bytes, openLegacyDb),
        throwsA(isA<BackupFormatException>()));
  });

  test('base corrompue → erreur claire', () {
    final z = Archive()
      ..addFile(ArchiveFile.bytes('MyFinance.db',
          utf8.encode('SQLite format 3\u0000 pas vraiment une base')));
    final bytes = Uint8List.fromList([...List.filled(8, 8), ...ZipEncoder().encode(z)]);
    expect(() => readBackup(bytes, openLegacyDb),
        throwsA(isA<BackupFormatException>()));
  });

  // Vraie sauvegarde : seulement si le chemin est fourni (jamais dans Git).
  final real = Platform.environment['REAL_MMBACKUP'];
  test('vraie sauvegarde (facultatif)', () {
    final r = readBackup(File(real!).readAsBytesSync(), openLegacyDb);
    expect(r.accounts.length, 3);
    expect(r.categories.length, 21);
    expect(r.transactions.length, 156);
    expect(r.transfers.length, 18);
    expect(r.reminders.length, 1);
    expect(r.uncategorizedCount, 9);
    expect(r.balancesOk, isTrue);
    expect(r.balanceCheck.map((c) => c.computed).toList()..sort(), [1186, 2150, 70000]);
  }, skip: real == null ? 'REAL_MMBACKUP non défini' : false);
}
