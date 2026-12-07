/// Sauvegarde automatique : logique pure (échéance, rotation, nom de fichier)
/// et exécution. L'enregistrement de la date de dernière sauvegarde est fait
/// par l'appelant (réglages).
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../../data/database.dart';
import 'budget_backup.dart';

enum AutoBackupFrequency { off, daily, weekly }

final RegExp _autoName = RegExp(r'^budget-(\d{8})-(\d{6})\.budgetbackup$');

/// Nom d'une sauvegarde automatique : `budget-YYYYMMDD-HHMMSS.budgetbackup`.
String backupFileName(DateTime t) => 'budget-${backupTimestamp(t)}$backupExtension';

/// Vrai si une sauvegarde automatique doit être faite maintenant.
///
/// - `daily` : une fois par jour calendaire (dès le lendemain de la précédente) ;
/// - `weekly` : 7 jours calendaires après la précédente ;
/// - jamais faite → due ; horloge revenue en arrière (dernière > maintenant) → due.
bool isAutoBackupDue(DateTime? last, DateTime now, AutoBackupFrequency f) {
  if (f == AutoBackupFrequency.off) return false;
  if (last == null || last.isAfter(now)) return true;
  final l = DateTime.utc(last.year, last.month, last.day);
  final n = DateTime.utc(now.year, now.month, now.day);
  final days = n.difference(l).inDays;
  return switch (f) {
    AutoBackupFrequency.daily => days >= 1,
    AutoBackupFrequency.weekly => days >= 7,
    AutoBackupFrequency.off => false,
  };
}

/// Sauvegardes automatiques à supprimer pour n'en garder que les [keep] plus
/// récentes (d'après l'horodatage du nom). Les autres fichiers (sauvegardes
/// manuelles, `avant-restauration-…`) ne sont jamais proposés. [keep] < 1 vaut 1.
List<File> filesToDelete(List<File> existing, int keep) {
  final auto = existing.where((f) => _autoName.hasMatch(p.basename(f.path))).toList()
    ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path))); // plus récent d'abord
  final k = keep < 1 ? 1 : keep;
  return auto.length <= k ? <File>[] : auto.sublist(k);
}

/// Fait la sauvegarde automatique si elle est due, puis supprime les plus anciennes.
/// Retourne le fichier créé, ou `null` si rien n'était dû.
Future<File?> runAutoBackupIfDue(
  AppDatabase db,
  Directory dir, {
  required int keep,
  required AutoBackupFrequency f,
  required DateTime? last,
  String? password,
  DateTime? now,
  int iterations = defaultKdfIterations,
}) async {
  final t = now ?? DateTime.now();
  if (!isAutoBackupDue(last, t, f)) return null;
  await dir.create(recursive: true);
  final bytes = await exportBackup(db, password: password, iterations: iterations, now: t);
  final file = await writeFileAtomically(File(p.join(dir.path, backupFileName(t))), bytes);

  final existing = await dir.list().where((e) => e is File).cast<File>().toList();
  for (final old in filesToDelete(existing, keep)) {
    try {
      await old.delete();
    } on FileSystemException {
      // Fichier déjà supprimé ou verrouillé : on réessaiera la prochaine fois.
    }
  }
  return file;
}
