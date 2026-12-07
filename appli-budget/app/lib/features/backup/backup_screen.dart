import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/kv_store.dart';
import '../../data/connection/connection.dart' show deviceBackupSecret, isDemo;
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/pick.dart';
import '../common/widgets.dart';
import 'auto_backup.dart';
import 'budget_backup.dart';
import 'export.dart';

/// Dossier privé de l'appli où vont les sauvegardes automatiques et de sécurité.
Future<Directory> backupDirectory() async {
  final base = await getApplicationSupportDirectory();
  final d = Directory(p.join(base.path, 'sauvegardes'));
  await d.create(recursive: true);
  return d;
}

/// Itérations PBKDF2 pour les sauvegardes chiffrées avec le secret du téléphone : le secret est
/// déjà aléatoire (256 bits), l'étirement de clé n'apporte rien et gèlerait l'écran.
const deviceKdfIterations = 1000;

/// Lance la sauvegarde automatique si elle est due (appelé au démarrage).
/// Chiffrée avec le secret du téléphone : jamais de copie en clair à côté de la base chiffrée.
Future<void> runAutoBackup(AppDatabase db, Map<String, String> settings, Future<void> Function(String) setLast) async {
  if (isDemo) return;
  final f = AutoBackupFrequency.values.asNameMap()[settings['backup.auto'] ?? 'weekly'] ?? AutoBackupFrequency.weekly;
  final last = DateTime.tryParse(settings['backup.last'] ?? '');
  final file = await runAutoBackupIfDue(db, await backupDirectory(),
      keep: int.tryParse(settings['backup.keep'] ?? '') ?? 7,
      f: f,
      last: last,
      password: await deviceBackupSecret(),
      iterations: deviceKdfIterations);
  if (file != null) await setLast(DateTime.now().toIso8601String());
}

Future<String?> _askPassword(BuildContext context, {required bool confirm, String title = 'Mot de passe'}) async {
  final a = TextEditingController(), b = TextEditingController();
  String? err;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'Mot de passe')),
          if (confirm) TextField(controller: b, obscureText: true, decoration: const InputDecoration(labelText: 'Encore une fois')),
          if (err != null) Text(err!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
          if (confirm)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Sans ce mot de passe, la sauvegarde est perdue : personne ne peut la rouvrir.'),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          FilledButton(
            onPressed: () {
              if (a.text.length < 6) return set(() => err = '6 caractères minimum');
              if (confirm && a.text != b.text) return set(() => err = 'Les deux mots de passe sont différents');
              Navigator.pop(c, a.text);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
}

/// Sauvegardes `.budgetbackup` (avec chiffrement optionnel), restauration avec aperçu, export CSV/Excel.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  List<File> _autoFiles = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (isDemo) return;
    final Directory d;
    try {
      d = await backupDirectory();
    } catch (_) {
      return; // dossier indisponible (tests) : liste vide
    }
    final files = await d.list().where((e) => e is File && e.path.endsWith(backupExtension)).cast<File>().toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
    if (mounted) setState(() => _autoFiles = files);
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } on BackupFormatException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, 'Erreur : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String name, Uint8List bytes, String mime) async {
    final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime);
    if (mounted) toast(context, uri == null ? 'Enregistrement annulé' : 'Fichier enregistré');
  }

  Future<void> _export({required bool encrypted}) => _run(() async {
        String? pw;
        if (encrypted) {
          pw = await _askPassword(context, confirm: true, title: 'Protéger la sauvegarde');
          if (pw == null) return;
        }
        final bytes = await exportBackup(ref.read(databaseProvider), password: pw);
        await _save(backupFileName(DateTime.now()), bytes, 'application/zip');
      });

  Future<void> _restoreBytes(Uint8List bytes) async {
    BackupPreview? preview;
    if (isEncryptedBackup(bytes)) {
      // Sauvegarde automatique de ce téléphone ? On essaie d'abord son secret.
      if (!isDemo) {
        try {
          preview = await readBackup(bytes, password: await deviceBackupSecret());
        } on BackupFormatException {
          preview = null;
        }
      }
      if (preview == null) {
        if (!mounted) return;
        final pw = await _askPassword(context, confirm: false, title: 'Sauvegarde protégée');
        if (pw == null) return;
        preview = await readBackup(bytes, password: pw);
      }
    } else {
      preview = await readBackup(bytes);
    }
    if (!mounted) return;
    const labels = {
      'accounts': 'comptes',
      'categories': 'catégories',
      'transactions': 'opérations',
      'transfers': 'virements',
      'recurring_rules': 'récurrents',
      'budgets': 'budgets',
      'rates': 'taux',
    };
    final ok = await confirm(
      context,
      'Restaurer cette sauvegarde ?',
      'Faite le ${longDate(preview.createdAt.toLocal())}.\n'
          '${preview.counts.entries.where((e) => labels.containsKey(e.key)).map((e) => '${e.value} ${labels[e.key]}').join(', ')}.\n\n'
          'Tes données actuelles seront REMPLACÉES. Une sauvegarde de sécurité est faite juste avant.',
      ok: 'Restaurer',
    );
    if (!ok) return;
    final db = ref.read(databaseProvider);
    if (!isDemo) {
      await safetyBackupBeforeRestore(db, await backupDirectory(),
          password: await deviceBackupSecret(), iterations: deviceKdfIterations);
    }
    await restoreBackup(db, preview);
    // Les réglages font partie de la sauvegarde : on recharge le cache.
    final saved = await ref.read(repositoryProvider).loadSettings();
    final kv = ref.read(keyValueStoreProvider);
    if (kv is DbKeyValueStore) kv.replaceAll(saved);
    ref.invalidate(appSettingsProvider);
    await ref.read(appSettingsProvider.notifier).set('onboarded', '1');
    if (mounted) toast(context, 'Sauvegarde restaurée');
    await _refresh();
  }

  Future<void> _restoreFromFile() => _run(() async {
        final f = await pickFileBytes();
        if (f == null) return;
        await _restoreBytes(f.bytes);
      });

  Future<void> _exportTable({required bool xlsx}) => _run(() async {
        final repo = ref.read(repositoryProvider);
        final rows = await repo.transactions(const TxFilter());
        final cats = await ref.read(categoryRepositoryProvider).all();
        final paths = buildCategoryPaths(cats);
        final stamp = backupTimestamp(DateTime.now());
        if (xlsx) {
          await _save('operations-$stamp.xlsx', exportXlsx(rows, categoryPath: paths),
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        } else {
          final text = exportCsv(rows, categoryPath: paths, withBom: true);
          await _save('operations-$stamp.csv', _utf8(text),
              'text/csv');
        }
      });

  static Uint8List _utf8(String s) => Uint8List.fromList(utf8.encode(s));

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appSettingsProvider);
    final n = ref.read(appSettingsProvider.notifier);
    final freq = AutoBackupFrequency.values.asNameMap()[s['backup.auto'] ?? 'weekly'] ?? AutoBackupFrequency.weekly;
    final keep = int.tryParse(s['backup.keep'] ?? '') ?? 7;
    final last = DateTime.tryParse(s['backup.last'] ?? '');
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegardes')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_busy) const LinearProgressIndicator(),
          const SectionTitle('Sauvegarder maintenant'),
          GlassCard(
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.lock_rounded),
                title: const Text('Sauvegarde protégée par mot de passe'),
                subtitle: const Text('Recommandé si le fichier quitte ton téléphone (cloud, e-mail)'),
                onTap: () => _export(encrypted: true),
              ),
              ListTile(
                leading: const Icon(Icons.save_alt_rounded),
                title: const Text('Sauvegarde simple'),
                subtitle: const Text('Lisible par n\'importe qui qui a le fichier'),
                onTap: () => _export(encrypted: false),
              ),
            ]),
          ),
          const SectionTitle('Restaurer'),
          GlassCard(
            padding: const EdgeInsets.all(4),
            child: ListTile(
              leading: const Icon(Icons.settings_backup_restore_rounded),
              title: const Text('Restaurer un fichier .budgetbackup'),
              subtitle: const Text('Aperçu avant de remplacer, sauvegarde de sécurité automatique'),
              onTap: _restoreFromFile,
            ),
          ),
          if (!isDemo) ...[
            const SectionTitle('Sauvegarde automatique'),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SegmentedButton<AutoBackupFrequency>(
                  segments: const [
                    ButtonSegment(value: AutoBackupFrequency.off, label: Text('Jamais')),
                    ButtonSegment(value: AutoBackupFrequency.daily, label: Text('Chaque jour')),
                    ButtonSegment(value: AutoBackupFrequency.weekly, label: Text('Chaque semaine')),
                  ],
                  selected: {freq},
                  onSelectionChanged: (v) => n.set('backup.auto', v.first.name),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(child: Text('Nombre de sauvegardes gardées')),
                  IconButton(
                    tooltip: 'Moins',
                    onPressed: keep > 1 ? () => n.set('backup.keep', '${keep - 1}') : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Text('$keep'),
                  IconButton(
                    tooltip: 'Plus',
                    onPressed: keep < 60 ? () => n.set('backup.keep', '${keep + 1}') : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ]),
                Text(
                  last == null ? 'Aucune sauvegarde automatique pour l\'instant.' : 'Dernière : ${longDate(last)}',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
                Text(
                  'Elles restent dans l\'espace privé de l\'appli, chiffrées avec une clé de ce téléphone : '
                  'elles protègent des erreurs, pas de la perte du téléphone. Pour une copie ailleurs, '
                  'utilise « Sauvegarde protégée par mot de passe » plus haut.',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ]),
            ),
            if (_autoFiles.isNotEmpty)
              GlassCard(
                padding: const EdgeInsets.all(4),
                child: Column(children: [
                  for (final f in _autoFiles.take(10))
                    ListTile(
                      dense: true,
                      title: Text(p.basename(f.path)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Restaurer',
                          icon: const Icon(Icons.restore_rounded),
                          onPressed: () => _run(() async => _restoreBytes(await f.readAsBytes())),
                        ),
                      ]),
                    ),
                ]),
              ),
          ],
          const SectionTitle('Exporter les opérations'),
          GlassCard(
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.grid_on_rounded),
                title: const Text('Excel (.xlsx)'),
                onTap: () => _exportTable(xlsx: true),
              ),
              ListTile(
                leading: const Icon(Icons.description_rounded),
                title: const Text('CSV (point-virgule, virgule décimale)'),
                onTap: () => _exportTable(xlsx: false),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
