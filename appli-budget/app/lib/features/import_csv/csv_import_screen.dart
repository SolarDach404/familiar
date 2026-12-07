import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import 'csv_parser.dart';

/// Champs à associer aux colonnes du fichier.
const _fields = {
  'date': 'Date',
  'amount': 'Montant',
  'type': 'Type (dépense/revenu)',
  'category': 'Catégorie',
  'account': 'Compte',
  'note': 'Note',
};

class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});
  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  List<List<String>>? rows;
  final map = <String, int?>{};
  DateFormatGuess dateFormat = DateFormatGuess.dmy;
  bool decimalComma = true;
  bool busy = false;

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
    if (f == null) return;
    final text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
    final r = parseCsv(text);
    if (r.length < 2) {
      if (mounted) toast(context, 'Fichier vide ou illisible');
      return;
    }
    final headers = r.first.map((h) => h.toLowerCase()).toList();
    int? find(List<String> keys) {
      for (var i = 0; i < headers.length; i++) {
        if (keys.any((k) => headers[i].contains(k))) return i;
      }
      return null;
    }

    map
      ..clear()
      ..addAll({
        'date': find(['date', 'jour']),
        'amount': find(['montant', 'amount', 'somme', 'valeur']),
        'type': find(['type', 'sens']),
        'category': find(['catég', 'categ', 'category']),
        'account': find(['compte', 'account']),
        'note': find(['note', 'libell', 'comment', 'description', 'memo']),
      });
    setState(() => rows = r);
    _guess();
  }

  void _guess() {
    final r = rows!;
    final d = map['date'], a = map['amount'];
    if (d != null) dateFormat = guessDateFormat(r.skip(1).map((x) => d < x.length ? x[d] : ''));
    if (a != null) decimalComma = guessDecimalComma(r.skip(1).map((x) => a < x.length ? x[a] : ''));
    setState(() {});
  }

  String _cell(List<String> row, String field) {
    final i = map[field];
    return i == null || i >= row.length ? '' : row[i];
  }

  Future<void> _import() async {
    if (map['date'] == null || map['amount'] == null) {
      toast(context, 'Associe au moins la date et le montant');
      return;
    }
    setState(() => busy = true);
    final db = ref.read(databaseProvider);
    final repo = ref.read(repoProvider);
    var n = 0, skipped = 0;
    try {
      await db.transaction(() async {
        final main = await repo.mainCurrency();
        final accByName = {for (final a in await repo.accounts(includeArchived: true)) a.name.toLowerCase(): a.id};
        final catByKey = {for (final c in await repo.categories(includeArchived: true)) '${c.type.index}|${c.name.toLowerCase()}': c.id};
        int? defaultAcc = accByName.values.firstOrNull;
        for (final row in rows!.skip(1)) {
          final date = parseDateWith(_cell(row, 'date'), dateFormat);
          final amount = parseAmount(_cell(row, 'amount'), decimalComma: decimalComma);
          if (date == null || amount == null || amount == 0) {
            skipped++;
            continue;
          }
          final typeText = _cell(row, 'type').toLowerCase();
          final type = typeText.isEmpty
              ? (amount < 0 ? TxType.expense : TxType.income)
              : (RegExp(r'rev|inc|cr[ée]d|\+|entr').hasMatch(typeText) ? TxType.income : TxType.expense);
          final accName = _cell(row, 'account').trim();
          int accId;
          if (accName.isNotEmpty) {
            accId = accByName[accName.toLowerCase()] ??= await db.into(db.accounts).insert(
                AccountsCompanion.insert(name: accName, currency: main));
          } else {
            defaultAcc ??= await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'Compte importé', currency: main));
            accId = defaultAcc;
          }
          final catName = _cell(row, 'category').trim();
          int? catId;
          if (catName.isNotEmpty) {
            final key = '${type.index}|${catName.toLowerCase()}';
            catId = catByKey[key] ??= await repo.createCategory(name: catName, type: type);
          }
          await db.into(db.transactions).insert(TransactionsCompanion.insert(
                type: type,
                accountId: accId,
                categoryId: Value(catId),
                amount: amount.abs(),
                date: date,
                note: Value(_cell(row, 'note').trim()),
              ));
          n++;
        }
      });
      if (mounted) toast(context, '$n opérations importées${skipped > 0 ? ', $skipped lignes ignorées' : ''}');
    } catch (e) {
      if (mounted) toast(context, 'Import annulé : $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final r = rows;
    return AppPage(
      title: 'Importer un CSV',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassCard(
            hero: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Fichier CSV exporté d\'une banque ou d\'un tableur (Excel : « Enregistrer sous… CSV »).',
                  style: TextStyle(color: s.mute)),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.file_open_rounded), label: const Text('Choisir le fichier')),
            ]),
          ),
          if (r != null) ...[
            const SectionLabel('Colonnes'),
            GlassCard(
              child: Column(children: [
                for (final e in _fields.entries)
                  Row(children: [
                    Expanded(child: Text(e.value)),
                    DropdownButton<int?>(
                      value: map[e.key],
                      items: [
                        const DropdownMenuItem(value: null, child: Text('—')),
                        for (var i = 0; i < r.first.length; i++) DropdownMenuItem(value: i, child: Text(r.first[i])),
                      ],
                      onChanged: (v) {
                        map[e.key] = v;
                        _guess();
                      },
                    ),
                  ]),
              ]),
            ),
            const SectionLabel('Formats détectés (à confirmer)'),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SegmentedButton<DateFormatGuess>(
                  segments: [for (final f in DateFormatGuess.values) ButtonSegment(value: f, label: Text(f.label))],
                  selected: {dateFormat},
                  onSelectionChanged: (v) => setState(() => dateFormat = v.first),
                ),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: const [ButtonSegment(value: true, label: Text('Virgule 12,50')), ButtonSegment(value: false, label: Text('Point 12.50'))],
                  selected: {decimalComma},
                  onSelectionChanged: (v) => setState(() => decimalComma = v.first),
                ),
              ]),
            ),
            const SectionLabel('Aperçu'),
            GlassCard(
              child: Column(children: [
                for (final row in r.skip(1).take(6))
                  Builder(builder: (_) {
                    final d = parseDateWith(_cell(row, 'date'), dateFormat);
                    final a = parseAmount(_cell(row, 'amount'), decimalComma: decimalComma);
                    final ok = d != null && a != null;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(ok ? Icons.check_rounded : Icons.close_rounded, color: ok ? s.ok : s.danger),
                      title: Text(ok ? '${formatShortDate(d)} · ${formatMoney(a, 'EUR', showCurrency: false)}' : 'Ligne illisible'),
                      subtitle: Text([_cell(row, 'category'), _cell(row, 'note')].where((x) => x.isNotEmpty).join(' · ')),
                    );
                  }),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: busy ? null : _import, child: Text('Importer ${r.length - 1} lignes')),
          ],
        ],
      ),
    );
  }
}
