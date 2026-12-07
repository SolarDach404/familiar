import 'dart:io';

import 'package:budget/data/database.dart';
import 'package:budget/features/backup/auto_backup.dart';
import 'package:budget/features/backup/budget_backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../data/test_db.dart';

void main() {
  group('isAutoBackupDue', () {
    final now = DateTime(2025, 3, 10, 9, 0);

    test('désactivée : jamais', () {
      expect(isAutoBackupDue(null, now, AutoBackupFrequency.off), false);
      expect(isAutoBackupDue(DateTime(2020), now, AutoBackupFrequency.off), false);
    });

    test('jamais faite : due', () {
      expect(isAutoBackupDue(null, now, AutoBackupFrequency.daily), true);
      expect(isAutoBackupDue(null, now, AutoBackupFrequency.weekly), true);
    });

    test('quotidienne : dès le jour calendaire suivant', () {
      expect(isAutoBackupDue(DateTime(2025, 3, 10, 0, 1), now, AutoBackupFrequency.daily), false);
      expect(isAutoBackupDue(DateTime(2025, 3, 9, 23, 59), now, AutoBackupFrequency.daily), true);
      expect(isAutoBackupDue(DateTime(2025, 2, 1), now, AutoBackupFrequency.daily), true);
    });

    test('hebdomadaire : 7 jours après', () {
      expect(isAutoBackupDue(DateTime(2025, 3, 4, 23), now, AutoBackupFrequency.weekly), false);
      expect(isAutoBackupDue(DateTime(2025, 3, 3, 23), now, AutoBackupFrequency.weekly), true);
    });

    test('horloge revenue en arrière : due', () {
      expect(isAutoBackupDue(DateTime(2025, 3, 12), now, AutoBackupFrequency.daily), true);
    });
  });

  test('backupFileName', () {
    expect(backupFileName(DateTime(2025, 1, 2, 3, 4, 5)), 'budget-20250102-030405.budgetbackup');
    expect(backupFileName(DateTime(2025, 12, 31, 23, 59, 59)), 'budget-20251231-235959.budgetbackup');
  });

  test('filesToDelete garde les N plus récentes et ignore les autres fichiers', () {
    final files = [
      File('/x/budget-20250103-080000.budgetbackup'),
      File('/x/budget-20250101-080000.budgetbackup'),
      File('/x/avant-restauration-20240101-000000.budgetbackup'),
      File('/x/budget-20250104-080000.budgetbackup'),
      File('/x/budget-20250102-080000.budgetbackup'),
      File('/x/notes.txt'),
      File('/x/budget-20250102-080000.budgetbackup.tmp'),
    ];
    final del = filesToDelete(files, 2).map((f) => p.basename(f.path)).toList();
    expect(del, ['budget-20250102-080000.budgetbackup', 'budget-20250101-080000.budgetbackup']);
    expect(filesToDelete(files, 10), isEmpty);
    expect(filesToDelete(files, 0).length, 3); // garde au moins 1
  });

  group('runAutoBackupIfDue', () {
    late AppDatabase db;
    late Directory dir;
    setUp(() async {
      db = memoryDb();
      await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'Courant'));
      dir = Directory(p.join((await Directory.systemTemp.createTemp('auto_backup')).path, 'sauvegardes'));
    });
    tearDown(() async {
      await db.close();
      if (await dir.parent.exists()) await dir.parent.delete(recursive: true);
    });

    test('rien si pas due', () async {
      final f = await runAutoBackupIfDue(db, dir,
          keep: 3, f: AutoBackupFrequency.daily, last: DateTime(2025, 3, 10, 1), now: DateTime(2025, 3, 10, 9));
      expect(f, isNull);
      expect(await dir.exists(), false);
    });

    test('crée la sauvegarde et supprime les plus anciennes', () async {
      await dir.create(recursive: true);
      for (final d in ['20250101', '20250102', '20250103']) {
        await File(p.join(dir.path, 'budget-$d-080000.budgetbackup')).writeAsString('ancienne');
      }
      await File(p.join(dir.path, 'avant-restauration-20240101-000000.budgetbackup')).writeAsString('garde');

      final f = await runAutoBackupIfDue(db, dir,
          keep: 2, f: AutoBackupFrequency.weekly, last: DateTime(2025, 1, 3), now: DateTime(2025, 1, 20, 7, 8, 9));
      expect(f, isNotNull);
      expect(p.basename(f!.path), 'budget-20250120-070809.budgetbackup');
      final preview = await readBackup(await f.readAsBytes());
      expect(preview.counts['accounts'], 1);

      final names = dir.listSync().map((e) => p.basename(e.path)).toList()..sort();
      expect(names, [
        'avant-restauration-20240101-000000.budgetbackup',
        'budget-20250103-080000.budgetbackup',
        'budget-20250120-070809.budgetbackup',
      ]);
    });

    test('avec mot de passe', () async {
      final f = await runAutoBackupIfDue(db, dir,
          keep: 5, f: AutoBackupFrequency.daily, last: null, password: 'pw', iterations: 1000);
      expect(isEncryptedBackup(await f!.readAsBytes()), true);
      expect((await readBackup(await f.readAsBytes(), password: 'pw')).counts['accounts'], 1);
    });
  });
}
