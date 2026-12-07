import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/period.dart';
import '../../data/db.dart';
import 'backup_service.dart';

/// Dossier des sauvegardes automatiques : visible depuis un gestionnaire de
/// fichiers ou un PC (Android/data/(appli)/files/sauvegardes).
Future<String?> autoBackupFolder() async {
  final base = Platform.isAndroid ? await getExternalStorageDirectory() : await getApplicationDocumentsDirectory();
  if (base == null) return null;
  final dir = Directory('${base.path}/sauvegardes');
  await dir.create(recursive: true);
  return dir.path;
}

/// Sauvegarde automatique si l'échéance est passée. Réglages :
/// `autoBackup` = off | daily | weekly ; `autoBackupKeep` = nombre gardé.
/// Renvoie le chemin écrit, ou null.
Future<String?> runAutoBackupIfDue(AppDatabase db, {bool force = false}) async {
  final mode = await db.getSetting('autoBackup') ?? 'off';
  if (mode == 'off' && !force) return null;
  final last = DateTime.tryParse(await db.getSetting('autoBackupLast') ?? '');
  final every = mode == 'daily' ? const Duration(days: 1) : const Duration(days: 7);
  if (!force && last != null && DateTime.now().difference(last) < every) return null;
  final folder = await autoBackupFolder();
  if (folder == null) return null;
  final bytes = await buildBackup(db);
  final name = 'auto_${isoDate(DateTime.now())}_${DateTime.now().millisecondsSinceEpoch}.budgetbackup';
  final file = File('$folder/$name');
  await file.writeAsBytes(bytes, flush: true);
  await db.putSetting('autoBackupLast', DateTime.now().toIso8601String());
  final keep = int.tryParse(await db.getSetting('autoBackupKeep') ?? '') ?? 7;
  final autos = Directory(folder)
      .listSync()
      .whereType<File>()
      .where((f) => f.uri.pathSegments.last.startsWith('auto_'))
      .toList()
    ..sort((a, b) => b.path.compareTo(a.path));
  for (final old in autos.skip(keep)) {
    await old.delete();
  }
  return file.path;
}

/// Copie de sécurité faite juste avant une restauration.
Future<String?> saveSafetyCopy(AppDatabase db) async {
  final folder = await autoBackupFolder();
  if (folder == null) return null;
  final file = File('$folder/avant-restauration_${DateTime.now().millisecondsSinceEpoch}.budgetbackup');
  await file.writeAsBytes(await buildBackup(db), flush: true);
  return file.path;
}
