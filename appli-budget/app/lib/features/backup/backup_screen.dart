import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/period.dart';
import '../../core/upkeep.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import 'auto_backup.dart';
import 'backup_service.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool busy = false;
  String? folder;

  @override
  void initState() {
    super.initState();
    _findFolder();
  }

  Future<void> _findFolder() async {
    try {
      final f = await autoBackupFolder();
      if (mounted) setState(() => folder = f);
    } catch (e) {
      debugPrint('Dossier des sauvegardes : $e'); // affiché « indisponible ici »
    }
  }

  Future<void> _export() async {
    final pw = await _askPassword(context, creating: true);
    if (pw == null) return;
    setState(() => busy = true);
    try {
      final bytes = await buildBackup(ref.read(databaseProvider), password: pw.isEmpty ? null : pw);
      final uri = await FilePicker.saveFile(
        fileName: 'budget_${isoDate(DateTime.now())}.budgetbackup',
        bytes: bytes,
      );
      if (mounted) toast(context, uri == null ? 'Sauvegarde annulée' : 'Sauvegarde enregistrée');
    } catch (e) {
      if (mounted) toast(context, 'Erreur : $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _restore() => pickAndRestore(context, ref, onBusy: (v) {
        if (mounted) setState(() => busy = v);
      });

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final mode = ref.watch(settingProvider('autoBackup')).value ?? 'off';
    final keep = int.tryParse(ref.watch(settingProvider('autoBackupKeep')).value ?? '') ?? 7;
    final last = ref.watch(settingProvider('autoBackupLast')).value;
    final db = ref.read(databaseProvider);
    return AppPage(
      title: 'Sauvegardes',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (busy) const LinearProgressIndicator(),
          GlassCard(
            hero: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Tes données restent sur ce téléphone. Fais une sauvegarde de temps en temps '
                  'et garde-la ailleurs (clé USB, PC…).', style: TextStyle(color: s.mute)),
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: busy ? null : _export, icon: const Icon(Icons.save_alt_rounded), label: const Text('Sauvegarder maintenant')),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: busy ? null : _restore, icon: const Icon(Icons.restore_rounded), label: const Text('Restaurer une sauvegarde…')),
            ]),
          ),
          const SectionLabel('Sauvegarde automatique'),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'off', label: Text('Non')),
                  ButtonSegment(value: 'daily', label: Text('Chaque jour')),
                  ButtonSegment(value: 'weekly', label: Text('Chaque sem.')),
                ],
                selected: {mode},
                onSelectionChanged: (v) => db.putSetting('autoBackup', v.first),
              ),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('Copies gardées')),
                IconButton(onPressed: keep > 1 ? () => db.putSetting('autoBackupKeep', '${keep - 1}') : null, icon: const Icon(Icons.remove_rounded), tooltip: 'Moins'),
                Text('$keep'),
                IconButton(onPressed: keep < 60 ? () => db.putSetting('autoBackupKeep', '${keep + 1}') : null, icon: const Icon(Icons.add_rounded), tooltip: 'Plus'),
              ]),
              Text('Dossier : ${folder ?? 'indisponible ici'}', style: TextStyle(color: s.mute, fontSize: 12)),
              if (last != null) Text('Dernière : ${last.substring(0, 16).replaceFirst('T', ' ')}', style: TextStyle(color: s.mute, fontSize: 12)),
              const SizedBox(height: 4),
              Text('Les copies automatiques ne sont pas chiffrées : le dossier est privé à l\'appli, '
                  'mais lisible si tu branches le téléphone à un PC.', style: TextStyle(color: s.mute, fontSize: 12)),
              TextButton(
                onPressed: () async {
                  final p = await runAutoBackupIfDue(db, force: true);
                  if (context.mounted) toast(context, p == null ? 'Indisponible ici' : 'Copie écrite');
                },
                child: const Text('Faire une copie automatique maintenant'),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

Future<String?> _askPassword(BuildContext context, {required bool creating}) => showDialog<String>(
      context: context,
      builder: (c) {
        final ctl = TextEditingController();
        return AlertDialog(
          title: Text(creating ? 'Mot de passe (facultatif)' : 'Mot de passe de la sauvegarde'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: ctl, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'Mot de passe')),
            if (creating)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Sans mot de passe, le fichier est lisible par qui l\'ouvre. '
                    'Avec, il est chiffré (AES-256). Si tu l\'oublies, la sauvegarde est perdue.'),
              ),
          ]),
          actions: [
            if (creating) TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text('Sans mot de passe')),
            FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('OK')),
          ],
        );
      },
    );

/// Choix du fichier, vérification, accord, copie de sécurité puis restauration.
/// Renvoie vrai si les données ont été restaurées.
Future<bool> pickAndRestore(BuildContext context, WidgetRef ref, {void Function(bool)? onBusy}) async {
  final db = ref.read(databaseProvider);
  try {
    final f = await FilePicker.pickFile();
    if (f == null) return false;
    final bytes = await f.readAsBytes();
    onBusy?.call(true);
    BackupPreview p;
    try {
      p = await readBackupFile(bytes);
    } on BackupException catch (e) {
      if (e.message != 'Mot de passe requis.' || !context.mounted) rethrow;
      onBusy?.call(false);
      final pw = await _askPassword(context, creating: false);
      if (pw == null) return false;
      onBusy?.call(true);
      p = await readBackupFile(bytes, password: pw);
    }
    onBusy?.call(false);
    if (!context.mounted) return false;
    final c = p.counts;
    final created = '${p.manifest['created'] ?? ''}'.split('T').first;
    if (!await confirm(
      context,
      'Restaurer cette sauvegarde ?',
      '${created.isEmpty ? '' : 'Du $created : '}${c['accounts']} comptes, '
          '${c['categories']} catégories, ${c['transactions']} opérations, ${c['transfers']} virements.\n\n'
          'Tes données actuelles seront REMPLACÉES. Une copie de sécurité est faite juste avant.',
      ok: 'Restaurer',
      danger: true,
    )) {
      return false;
    }
    String? safety;
    try {
      safety = await saveSafetyCopy(db);
    } catch (e) {
      debugPrint('Copie de sécurité : $e');
    }
    if (safety == null) {
      if (!context.mounted ||
          !await confirm(context, 'Continuer sans copie de sécurité ?',
              'La copie de tes données actuelles a échoué. Si tu continues, elles seront perdues.',
              ok: 'Continuer', danger: true)) {
        return false;
      }
    }
    onBusy?.call(true);
    await restoreData(db, p.data);
    await db.putSetting('onboarded', '1');
    await runUpkeep(db, force: true);
    if (context.mounted) toast(context, 'Restauré.${safety == null ? '' : ' Copie de sécurité : $safety'}');
    return true;
  } on BackupException catch (e) {
    if (context.mounted) toast(context, e.message);
  } catch (e) {
    debugPrint('Restauration : $e');
    // La restauration est une seule transaction : en cas d'échec, rien n'a changé.
    if (context.mounted) toast(context, 'La restauration a échoué. Tes données n\'ont pas changé.');
  } finally {
    onBusy?.call(false);
  }
  return false;
}
