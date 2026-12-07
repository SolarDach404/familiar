import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/pick.dart';
import '../common/widgets.dart';
import 'csv_import.dart';

const _fieldLabels = {
  CsvField.date: 'Date',
  CsvField.amount: 'Montant',
  CsvField.type: 'Type (dépense/revenu)',
  CsvField.category: 'Catégorie',
  CsvField.account: 'Compte',
  CsvField.note: 'Note',
  CsvField.ignore: 'Ignorer',
};

/// Import générique CSV : correspondance des colonnes devinée puis confirmée, aperçu, import tout-ou-rien.
class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});
  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  CsvSheet? _sheet;
  String _fileName = '';
  Map<int, CsvField> _mapping = {};
  CsvDateFormat _dateFormat = CsvDateFormat.dmySlash;
  DecimalSep _decimal = DecimalSep.comma;
  bool _hasHeader = true;
  int? _accountId;
  String? _error;
  bool _busy = false;

  List<String> _column(int i) => [
        for (final r in (_sheet?.rows ?? const <List<String>>[]).skip(_hasHeader ? 1 : 0).take(200))
          if (i < r.length) r[i],
      ];

  void _redetect() {
    final s = _sheet;
    if (s == null) return;
    _mapping = guessMapping(_hasHeader ? s.header : List.filled(s.columnCount, ''));
    for (var i = 0; i < s.columnCount; i++) {
      _mapping.putIfAbsent(i, () => CsvField.ignore);
    }
    final dateCol = _mapping.entries.where((e) => e.value == CsvField.date).map((e) => e.key).firstOrNull;
    final amountCol = _mapping.entries.where((e) => e.value == CsvField.amount).map((e) => e.key).firstOrNull;
    if (dateCol != null) _dateFormat = detectDateFormat(_column(dateCol)).format;
    if (amountCol != null) _decimal = detectDecimal(_column(amountCol));
  }

  Future<void> _pick() async {
    setState(() => _error = null);
    final f = await pickFileBytes(type: FileType.custom, extensions: const ['csv', 'txt']);
    if (f == null) return;
    try {
      final bytes = f.bytes;
      String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        text = latin1.decode(bytes); // vieux exports Excel Windows
      }
      final sheet = parseCsvText(text);
      if (sheet.rows.isEmpty) throw const FormatException('fichier vide');
      setState(() {
        _sheet = sheet;
        _fileName = f.name;
        _redetect();
      });
    } catch (e) {
      setState(() => _error = 'Fichier illisible : $e');
    }
  }

  CsvPreview? _preview(List<Account> accounts) {
    final s = _sheet;
    if (s == null) return null;
    if (!_mapping.values.contains(CsvField.date) || !_mapping.values.contains(CsvField.amount)) return null;
    final acc = accounts.where((a) => a.id == _accountId).firstOrNull ?? accounts.firstOrNull;
    return buildPreview(s, _mapping, _dateFormat, _decimal, defaultAccount: acc?.name, hasHeader: _hasHeader);
  }

  Future<void> _import(CsvPreview p, int accountId) async {
    setState(() => _busy = true);
    try {
      final r = await importCsvRows(ref.read(databaseProvider), p, defaultAccountId: accountId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Import terminé'),
          content: Text('${r.imported} opération(s) importée(s), ${r.skipped} ligne(s) ignorée(s).'
              '${r.createdCategories.isEmpty ? '' : '\nCatégories créées : ${r.createdCategories.join(', ')}'}'
              '${r.createdAccounts.isEmpty ? '' : '\nComptes créés : ${r.createdAccounts.join(', ')}'}'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      if (mounted) Navigator.of(context).maybePop();
    } catch (e) {
      setState(() => _error = 'Import annulé, rien n\'a été modifié : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final s = _sheet;
    final t = Theme.of(context);
    final p = _preview(accounts);
    final accountId = _accountId ?? accounts.firstOrNull?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Importer un fichier CSV')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Un fichier CSV d\'une banque ou d\'un tableur (dans Excel : « Enregistrer sous » → CSV). '
                'Les colonnes sont devinées, tu peux les corriger avant d\'importer.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.table_view_rounded),
              label: Text(s == null ? 'Choisir le fichier' : 'Autre fichier ($_fileName)'),
            ),
          ]),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: t.colorScheme.error))),
        if (s != null) ...[
          const SectionTitle('Colonnes'),
          GlassCard(
            child: Column(children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('La première ligne contient les titres'),
                value: _hasHeader,
                onChanged: (v) => setState(() {
                  _hasHeader = v;
                  _redetect();
                }),
              ),
              for (var i = 0; i < s.columnCount; i++)
                Row(children: [
                  Expanded(
                    child: Text(
                      '${_hasHeader && i < s.header.length ? s.header[i] : 'Colonne ${i + 1}'}'
                      '  ·  ${_column(i).take(2).join(' | ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<CsvField>(
                    value: _mapping[i] ?? CsvField.ignore,
                    items: [for (final f in CsvField.values) DropdownMenuItem(value: f, child: Text(_fieldLabels[f]!))],
                    onChanged: (v) => setState(() {
                      if (v != CsvField.ignore) {
                        // une seule colonne par champ
                        for (final k in _mapping.keys.toList()) {
                          if (_mapping[k] == v) _mapping[k] = CsvField.ignore;
                        }
                      }
                      _mapping[i] = v ?? CsvField.ignore;
                    }),
                  ),
                ]),
            ]),
          ),
          const SectionTitle('Format (à confirmer)'),
          GlassCard(
            child: Column(children: [
              DropdownButtonFormField<CsvDateFormat>(
                initialValue: _dateFormat,
                decoration: const InputDecoration(labelText: 'Format des dates'),
                items: [for (final f in CsvDateFormat.values) DropdownMenuItem(value: f, child: Text(f.pattern))],
                onChanged: (v) => setState(() => _dateFormat = v ?? _dateFormat),
              ),
              DropdownButtonFormField<DecimalSep>(
                initialValue: _decimal,
                decoration: const InputDecoration(labelText: 'Séparateur décimal'),
                items: const [
                  DropdownMenuItem(value: DecimalSep.comma, child: Text('Virgule (12,50)')),
                  DropdownMenuItem(value: DecimalSep.dot, child: Text('Point (12.50)')),
                ],
                onChanged: (v) => setState(() => _decimal = v ?? _decimal),
              ),
              if (accounts.isNotEmpty)
                DropdownButtonFormField<int>(
                  initialValue: accountId,
                  decoration: const InputDecoration(labelText: 'Compte par défaut'),
                  items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.name))],
                  onChanged: (v) => setState(() => _accountId = v),
                ),
            ]),
          ),
          const SectionTitle('Aperçu'),
          if (p == null)
            const Text('Choisis au moins la colonne « Date » et la colonne « Montant ».')
          else ...[
            Text('${p.valid.length} ligne(s) prête(s), ${p.invalid.length} en erreur (ignorées).'),
            const SizedBox(height: 8),
            GlassCard(
              padding: const EdgeInsets.all(4),
              child: Column(children: [
                for (final r in p.rows.take(12))
                  ListTile(
                    dense: true,
                    leading: Icon(r.ok ? Icons.check_rounded : Icons.close_rounded,
                        color: r.ok ? t.colorScheme.primary : t.colorScheme.error, semanticLabel: r.ok ? 'OK' : 'Erreur'),
                    title: Text(r.ok
                        ? '${r.day} · ${r.type == TxType.expense ? '−' : '+'}${((r.cents ?? 0) / 100).toStringAsFixed(2)} · ${r.category ?? 'Sans catégorie'}'
                        : 'Ligne ${r.line} : ${r.errors.join(', ')}'),
                    subtitle: r.ok && r.note.isNotEmpty ? Text(r.note, maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            if (accounts.isEmpty) const Text('Crée d\'abord un compte (Comptes) pour importer.'),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _busy || p.valid.isEmpty || accountId == null ? null : () => _import(p, accountId),
              icon: const Icon(Icons.download_done_rounded),
              label: Text('Importer ${p.valid.length} opération(s)'),
            ),
          ],
        ],
      ]),
    );
  }
}
