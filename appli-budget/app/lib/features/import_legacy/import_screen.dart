import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import '../categories/category_editor.dart' show showIconPicker;
import 'importer.dart';
import 'legacy_opener.dart';
import 'mmbackup_reader.dart';

/// Import d'une sauvegarde `.mmbackup` de l'ancienne appli, avec aperçu.
class ImportLegacyScreen extends ConsumerStatefulWidget {
  const ImportLegacyScreen({super.key});
  @override
  ConsumerState<ImportLegacyScreen> createState() => _ImportLegacyScreenState();
}

class _ImportLegacyScreenState extends ConsumerState<ImportLegacyScreen> {
  LegacyBackup? b;
  String? error;
  bool busy = false;
  bool force = false;
  final names = <String, TextEditingController>{};
  final iconMap = <String, String>{};
  ImportResult? done;

  Future<void> _pick() async {
    setState(() {
      error = null;
      done = null;
    });
    final f = await FilePicker.pickFile();
    if (f == null) return;
    setState(() => busy = true);
    try {
      final bytes = await f.readAsBytes();
      final r = readBackup(bytes, openLegacyDb);
      names
        ..clear()
        ..addAll({for (final c in r.categories) c.uid: TextEditingController(text: c.displayTitle)});
      setState(() => b = r);
    } on BackupFormatException catch (e) {
      setState(() => error = e.message);
    } catch (e) {
      setState(() => error = 'Lecture impossible : $e');
    } finally {
      setState(() => busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => busy = true);
    try {
      final r = await importBackup(
        ref.read(databaseProvider),
        b!,
        names: {for (final e in names.entries) e.key: e.value.text},
        iconMap: iconMap,
        force: force,
      );
      setState(() => done = r);
    } catch (e) {
      setState(() => error = 'Import annulé (rien n\'a été modifié) : $e');
    } finally {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final t = Theme.of(context).textTheme;
    return AppPage(
      title: 'Importer mon ancienne appli',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          GlassCard(
            hero: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Choisis ton fichier .mmbackup (sauvegarde de « Gestion budget - dépenses »). '
                  'Il est lu sans être modifié, et rien ne part sur Internet.', style: TextStyle(color: s.mute)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: busy ? null : _pick,
                icon: const Icon(Icons.file_open_rounded),
                label: Text(b == null ? 'Choisir le fichier' : 'Choisir un autre fichier'),
              ),
            ]),
          ),
          if (busy) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GlassCard(tint: s.danger, child: Text(error!, style: TextStyle(color: s.danger))),
            ),
          if (done != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GlassCard(
                tint: s.ok,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Import terminé ✦', style: t.titleLarge),
                  const SizedBox(height: 6),
                  Text('${done!.accounts} comptes, ${done!.categories} catégories, ${done!.transactions} opérations, '
                      '${done!.transfers} virements, ${done!.reminders} rappel(s).'),
                  if (done!.skippedReminders > 0)
                    Text('${done!.skippedReminders} paiement(s) récurrent(s) non importé(s) : format pas encore connu. '
                        'Recrée-les dans « Récurrences ».', style: TextStyle(color: s.mute)),
                ]),
              ),
            ),
          if (b != null && done == null) ..._preview(b!, s, t),
        ],
      ),
    );
  }

  List<Widget> _preview(LegacyBackup b, BriefingStyle s, TextTheme t) => [
        const SectionLabel('Aperçu'),
        GlassCard(
          child: Wrap(spacing: 18, runSpacing: 10, children: [
            _Count('comptes', b.accounts.length),
            _Count('catégories', b.categories.length),
            _Count('opérations', b.transactions.length),
            _Count('virements', b.transfers.length),
            _Count('rappels', b.reminders.length),
            _Count('sans catégorie', b.uncategorizedCount),
          ]),
        ),
        if (b.warnings.isNotEmpty) ...[
          const SectionLabel('Avertissements'),
          GlassCard(
            tint: s.accent,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final w in b.warnings) Text('• $w'),
            ]),
          ),
        ],
        const SectionLabel('Contrôle des soldes'),
        GlassCard(
          child: Column(children: [
            for (final c in b.balanceCheck)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(c.ok ? Icons.check_circle_rounded : Icons.error_rounded, color: c.ok ? s.ok : s.danger,
                    semanticLabel: c.ok ? 'Solde exact' : 'Écart'),
                title: Text(c.title),
                subtitle: c.ok
                    ? null
                    : Text('Écart : calculé ${formatMoney(c.computed, 'EUR')} / enregistré ${formatMoney(c.stored ?? 0, 'EUR')}',
                        style: TextStyle(color: s.danger)),
                trailing: AmountText(c.computed,
                    b.accounts.firstWhere((a) => a.uid == c.accountUid).currency,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        const SectionLabel('Noms et icônes des catégories'),
        Text('Les catégories d\'origine de l\'ancienne appli n\'ont pas de nom enregistré : '
            'vérifie les noms proposés. Touche une icône pour la changer.', style: TextStyle(color: s.mute, fontSize: 12)),
        const SizedBox(height: 8),
        GlassCard(
          child: Column(children: [
            for (final c in b.categories)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  IconButton(
                    tooltip: 'Changer l\'icône',
                    onPressed: () async {
                      final k = await showIconPicker(context, iconMap[c.icon] ?? c.icon);
                      if (k != null) setState(() => iconMap[c.icon] = k);
                    },
                    icon: IconBadge(icon: iconFor(iconMap[c.icon] ?? c.icon), color: Color(c.color), size: 36),
                  ),
                  Expanded(
                    child: TextField(
                      controller: names[c.uid],
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: c.type == 'Income' ? 'Revenu' : 'Dépense',
                        helperText: c.isDefault ? 'catégorie d\'origine (« ${c.icon} »)' : null,
                      ),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        if (!b.balancesOk)
          CheckboxListTile(
            value: force,
            onChanged: (v) => setState(() => force = v ?? false),
            title: const Text('Importer quand même, malgré l\'écart'),
          ),
        FilledButton.icon(
          onPressed: busy || (!b.balancesOk && !force) ? null : _import,
          icon: const Icon(Icons.download_done_rounded),
          label: const Text('Importer'),
        ),
        const SizedBox(height: 8),
        Text('Tu peux réimporter plus tard : rien ne sera dupliqué.', textAlign: TextAlign.center, style: TextStyle(color: s.mute, fontSize: 12)),
      ];
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.n);
  final String label;
  final int n;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        GlowText('$n', style: Theme.of(context).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(color: context.bs.mute, fontSize: 12)),
      ]);
}
