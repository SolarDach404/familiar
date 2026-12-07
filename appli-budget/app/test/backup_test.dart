import 'dart:convert';
import 'dart:io';

import 'package:budget/data/db.dart';
import 'package:budget/data/templates.dart';
import 'package:budget/features/backup/backup_service.dart';
import 'package:budget/features/import_legacy/importer.dart';
import 'package:budget/features/import_legacy/legacy_opener.dart';
import 'package:budget/features/import_legacy/mmbackup_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

Future<AppDatabase> filled() async {
  final db = memoryDb();
  await importBackup(db, readBackup(File('test/fixtures/fake_v35.mmbackup').readAsBytesSync(), openLegacyDb));
  await seedTemplates(db); // ne fait rien : des catégories existent déjà
  await db.putSetting('monthStartDay', '25');
  return db;
}

void main() {
  test('aller-retour sans mot de passe : données identiques', () async {
    final a = await filled();
    final bytes = await buildBackup(a);
    final preview = await readBackupFile(bytes);
    expect(preview.encrypted, isFalse);
    expect(preview.counts['transactions'], 5);
    final b = memoryDb();
    await restoreData(b, preview.data);
    expect(jsonEncode(await exportData(b)), jsonEncode(await exportData(a)));
    await a.close();
    await b.close();
  });

  test('aller-retour chiffré, mauvais mot de passe refusé', () async {
    final a = await filled();
    final bytes = await buildBackup(a, password: 'secret');
    expect(utf8.decode(bytes, allowMalformed: true).contains('Courant'), isFalse);
    await expectLater(readBackupFile(bytes, password: 'faux'), throwsA(isA<BackupException>()));
    await expectLater(readBackupFile(bytes), throwsA(isA<BackupException>()));
    final p = await readBackupFile(bytes, password: 'secret');
    final b = memoryDb();
    await restoreData(b, p.data);
    expect(jsonEncode(await exportData(b)), jsonEncode(await exportData(a)));
    await a.close();
    await b.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('restauration remplace tout (pas de mélange)', () async {
    final a = await filled();
    final p = await readBackupFile(await buildBackup(a));
    final b = memoryDb();
    await seedTemplates(b);
    await restoreData(b, p.data);
    expect((await b.select(b.categories).get()).length, 3);
    await a.close();
    await b.close();
  });

  test('fichier abîmé refusé', () async {
    await expectLater(readBackupFile(utf8.encode('nope')), throwsA(isA<BackupException>()));
  });
}
