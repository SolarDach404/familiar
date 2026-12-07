import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/pick.dart';
import '../common/widgets.dart';
import 'mmbackup_importer.dart';
import 'mmbackup_reader.dart';

/// Import d'une sauvegarde `.mmbackup` de l'ancienne appli, avec aperçu.
/// Le fichier est choisi avec le sélecteur Android (aucune permission de stockage) et lu sans être modifié.
class ImportLegacyScreen extends ConsumerStatefulWidget {
  const ImportLegacyScreen({super.key});
  @override
  ConsumerState<ImportLegacyScreen> createState() => _ImportLegacyScreenState();
}

class _ImportLegacyScreenState extends ConsumerState<ImportLegacyScreen> {
  MmBackupData? _data;
  String? _error;
  bool _busy = false;
  bool _force = false;
  final Map<String, TextEditingController> _names = {};

  @override
  void dispose() {
    for (final c in _names.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final f = await pickFileBytes();
      if (f == null) return;
      final d = await readMmBackup(f.bytes);
      for (final c in _names.values) {
        c.dispose();
      }
      _names
        ..clear()
        ..addAll({for (final c in d.categories) c.uid: TextEditingController(text: c.displayTitle)});
      setState(() => _data = d);
    } on BackupError catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Fichier illisible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final d = _data!;
    setState(() => _busy = true);
    try {
      final r = await importMmBackup(
        ref.read(databaseProvider),
        d,
        categoryNames: {
          for (final c in d.categories)
            if (_names[c.uid] != null && _names[c.uid]!.text.trim() != c.displayTitle) c.uid: _names[c.uid]!.text,
        },
        force: _force,
      );
      await ref.read(appSettingsProvider.notifier).set('mainCurrency', d.defaultCurrency);
      await ref.read(appSettingsProvider.notifier).set('onboarded', '1');
      // L'import a pu écrire le rappel quotidien directement en base : on resynchronise le cache.
      final saved = await ref.read(repositoryProvider).loadSettings();
      for (final k in const ['reminder.daily.enabled', 'reminder.daily.time']) {
        if (saved[k] != null) await ref.read(appSettingsProvider.notifier).set(k, saved[k]);
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Import terminé'),
          content: Text('${r.accounts} comptes, ${r.categories} catégories, ${r.transactions} opérations, '
              '${r.transfers} virements, ${r.reminders} rappel(s).'
              '${r.transactionsUpdated > 0 ? '\nDéjà présentes, laissées telles quelles : ${r.transactionsUpdated}.' : ''}'
              '${r.skipped.isEmpty ? '' : '\nIgnorés : ${r.skipped.join(' ; ')}'}'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      if (mounted) Navigator.of(context).maybePop();
    } on ImportBlocked {
      setState(() => _error = 'Écart de solde : import bloqué. Coche « Importer quand même » si tu connais l\'écart.');
    } catch (e) {
      setState(() => _error = 'Import annulé, rien n\'a été modifié : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Importer mon ancienne appli')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choisis ta sauvegarde « .mmbackup » (appli « Gestion budget - dépenses »). '
                'Elle est lue sans être modifiée. Ton e-mail et tes jetons de synchronisation ne sont jamais lus.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.file_open_rounded),
              label: Text(d == null ? 'Choisir le fichier' : 'Choisir un autre fichier'),
            ),
          ]),
        ),
        if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_error!, style: TextStyle(color: t.colorScheme.error)),
          ),
        if (d != null) ...[
          const SectionTitle('Aperçu'),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d.accounts.length} comptes · ${d.categories.length} catégories · ${d.transactions.length} opérations'
                  ' · ${d.transfers.length} virements · ${d.reminders.length} rappel(s)'),
              Text('${d.uncategorized} opération(s) sans catégorie → « Sans catégorie »'),
              Text('Devise principale : ${d.defaultCurrency} · base v${d.dbUserVersion}'),
              for (final w in d.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('⚠ $w', style: TextStyle(color: t.colorScheme.tertiary)),
                ),
            ]),
          ),
          const SectionTitle('Soldes contrôlés'),
          GlassCard(
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              for (final b in d.balanceCheck)
                ListTile(
                  leading: Icon(b.ok ? Icons.check_circle_rounded : Icons.error_rounded,
                      color: b.ok ? t.colorScheme.primary : t.colorScheme.error, semanticLabel: b.ok ? 'OK' : 'Écart'),
                  title: Text(b.title),
                  subtitle: b.ok
                      ? null
                      : Text('Écart ${format(Money(b.gap, d.accounts.firstWhere((a) => a.uid == b.accountUid).currency))}'),
                  trailing: MoneyText(Money(b.computed, d.accounts.firstWhere((a) => a.uid == b.accountUid).currency)),
                ),
            ]),
          ),
          const SectionTitle('Noms des catégories (modifiables)'),
          GlassCard(
            child: Column(children: [
              for (final c in d.categories)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: TextField(
                    controller: _names[c.uid],
                    decoration: InputDecoration(
                      labelText: '${c.type == 'Income' ? 'Revenu' : 'Dépense'}${c.isDefault ? ' · catégorie d\'origine (${c.icon})' : ''}',
                      isDense: true,
                    ),
                  ),
                ),
            ]),
          ),
          if (!d.balancesOk)
            CheckboxListTile(
              title: const Text('Importer quand même (je connais l\'écart)'),
              value: _force,
              onChanged: (v) => setState(() => _force = v ?? false),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy || (!d.balancesOk && !_force) ? null : _import,
            icon: const Icon(Icons.download_done_rounded),
            label: const Text('Importer (tout ou rien)'),
          ),
          const SizedBox(height: 8),
          Text('Tu peux réimporter plus tard une sauvegarde plus récente : seules les nouveautés sont ajoutées, '
              'tes modifications sont gardées (une opération supprimée ici reviendrait).',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ],
      ]),
    );
  }
}
