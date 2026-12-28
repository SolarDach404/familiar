import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/calc.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import '../budgets/budgets_screen.dart' show budgetAlertFor;
import '../categories/category_editor.dart';

/// Ajout rapide : montant (clavier calculatrice) → catégorie → ✓.
class QuickAddScreen extends ConsumerStatefulWidget {
  const QuickAddScreen({
    super.key,
    this.txId,
    this.initialType = TxType.expense,
  });
  final int? txId;
  final TxType initialType;

  @override
  ConsumerState<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends ConsumerState<QuickAddScreen> {
  late TxType type = widget.initialType;
  String expr = '';
  int? categoryId;
  int? accountId;
  DateTime date = dateOnly(DateTime.now());
  final note = TextEditingController();
  bool planned = false;
  String? foreignCurrency;
  final converted = TextEditingController();
  List<Category> ordered = [];
  bool loaded = false;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(repoProvider);
    if (widget.txId != null) {
      final t = await repo.transaction(widget.txId!);
      if (t != null) {
        type = t.type;
        categoryId = t.categoryId;
        accountId = t.accountId;
        date = t.date;
        note.text = t.note;
        planned = t.status == TxStatus.planned;
        if (t.originalCurrency != null && t.originalAmount != null) {
          foreignCurrency = t.originalCurrency;
          expr = centsToInput(t.originalAmount!);
          converted.text = centsToInput(t.amount);
        } else {
          expr = centsToInput(t.amount);
        }
      }
    }
    final accs = await repo.accounts();
    accountId ??=
        (accs.where((a) => a.favorite).firstOrNull ?? accs.firstOrNull)?.id;
    await _loadCats();
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _loadCats() async {
    final repo = ref.read(repoProvider);
    final cats = await repo.categoriesByUse(type);
    // La catégorie de l'opération reste visible même si elle est archivée.
    if (categoryId != null && !cats.any((c) => c.id == categoryId)) {
      final own = await repo.category(categoryId!);
      if (own != null && own.type == type) cats.insert(0, own);
    }
    ordered = cats;
    if (mounted) setState(() {});
  }

  int? get amount => evaluateCents(expr);

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (expr.isNotEmpty) expr = expr.substring(0, expr.length - 1);
      } else if (k == 'C') {
        expr = '';
      } else if ('+−×÷'.contains(k)) {
        if (expr.isEmpty) return;
        if ('+−×÷'.contains(expr[expr.length - 1])) {
          expr = expr.substring(0, expr.length - 1);
        }
        expr += k;
      } else if (k == ',') {
        final last = expr.split(RegExp('[+−×÷]')).last;
        if (!last.contains(',')) expr += last.isEmpty ? '0,' : ',';
      } else {
        final last = expr.split(RegExp('[+−×÷]')).last;
        final dec = last.indexOf(',');
        if (dec >= 0 && last.length - dec > 2) return; // 2 décimales max
        if (expr.length < 24) expr += k;
      }
      _syncConverted();
    });
  }

  void _syncConverted() async {
    if (foreignCurrency == null) return;
    final accs = ref.read(allAccountsProvider).value ?? [];
    final acc = accs
        .where((b) => b.account.id == accountId)
        .firstOrNull
        ?.account;
    final a = amount;
    if (acc == null || a == null) return;
    final rates = await ref.read(repoProvider).rateTable();
    final r = rates.rate(foreignCurrency!, acc.currency);
    if (r != null && mounted) converted.text = centsToInput(convertCents(a, r));
  }

  Future<void> _save() async {
    // Double appui sur ✓ : une seule opération.
    if (saving) return;
    final a = amount;
    if (a == null || a <= 0) {
      toast(context, 'Tape un montant');
      return;
    }
    if (accountId == null) {
      toast(context, "Crée d'abord un compte");
      return;
    }
    int accAmount = a;
    if (foreignCurrency != null) {
      final c = parseCents(converted.text);
      if (c == null || c <= 0) {
        toast(context, 'Indique le montant débité sur le compte');
        return;
      }
      accAmount = c;
    }
    saving = true;
    await ref
        .read(repoProvider)
        .saveTransaction(
          TransactionsCompanion(
            id: widget.txId == null
                ? const Value.absent()
                : Value(widget.txId!),
            type: Value(type),
            accountId: Value(accountId!),
            categoryId: Value(categoryId),
            amount: Value(accAmount),
            originalAmount: Value(foreignCurrency == null ? null : a),
            originalCurrency: Value(foreignCurrency),
            date: Value(date),
            note: Value(note.text.trim()),
            status: Value(planned ? TxStatus.planned : TxStatus.paid),
          ),
        );
    final alert = type == TxType.expense && !planned
        ? await budgetAlertFor(ref.read(repoProvider), categoryId, date: date)
        : null;
    if (!mounted) return;
    if (alert != null) toast(context, alert);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final accs = ref.watch(allAccountsProvider).value ?? [];
    final acc = accs
        .where((b) => b.account.id == accountId)
        .firstOrNull
        ?.account;
    final cur = foreignCurrency ?? acc?.currency ?? 'EUR';
    final a = amount;
    final tops = ordered;
    return AppPage(
      title: widget.txId == null
          ? 'Nouvelle opération'
          : "Modifier l'opération",
      actions: [
        if (widget.txId != null)
          IconButton(
            tooltip: 'Supprimer',
            icon: Icon(Icons.delete_outline_rounded, color: s.danger),
            onPressed: () async {
              if (await confirm(
                context,
                'Supprimer cette opération ?',
                'Elle disparaîtra du solde et des rapports.',
                ok: 'Supprimer',
                danger: true,
              )) {
                await ref.read(repoProvider).deleteTransaction(widget.txId!);
                if (context.mounted) context.pop();
              }
            },
          ),
      ],
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    children: [
                      Center(
                        child: SegmentedButton<TxType>(
                          segments: const [
                            ButtonSegment(
                              value: TxType.expense,
                              label: Text('Dépense'),
                              icon: Icon(Icons.south_east_rounded),
                            ),
                            ButtonSegment(
                              value: TxType.income,
                              label: Text('Revenu'),
                              icon: Icon(Icons.north_east_rounded),
                            ),
                          ],
                          selected: {type},
                          onSelectionChanged: (v) {
                            setState(() {
                              type = v.first;
                              categoryId = null;
                            });
                            _loadCats();
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        hero: true,
                        radius: 30,
                        child: Column(
                          children: [
                            Text(
                              expr.isEmpty ? '0' : expr,
                              style: TextStyle(
                                color: s.mute,
                                fontSize: 16,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              child: GlowText(
                                formatMoney(a ?? 0, cur),
                                style: Theme.of(context).textTheme.displaySmall!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: type == TxType.expense
                                          ? s.ink
                                          : s.ok,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: Icon(
                              iconFor(acc?.icon ?? 'wallet'),
                              size: 18,
                            ),
                            label: Text(acc?.name ?? 'Compte'),
                            onPressed: () async {
                              final p = await pickAccount(
                                context,
                                accs
                                    .map((b) => b.account)
                                    .where((x) => !x.archived || x.id == accountId)
                                    .toList(),
                                selected: accountId,
                              );
                              if (p == null) return;
                              setState(() {
                                accountId = p.id;
                                if (foreignCurrency == p.currency) foreignCurrency = null;
                              });
                              _syncConverted();
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.event_rounded, size: 18),
                            label: Text(_dateLabel()),
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                                locale: const Locale('fr'),
                              );
                              if (d != null) {
                                setState(() {
                                  final today = dateOnly(DateTime.now());
                                  // Une date future est « prévue » ; revenir à une date passée l'annule.
                                  if (d.isAfter(today)) {
                                    planned = true;
                                  } else if (date.isAfter(today)) {
                                    planned = false;
                                  }
                                  date = d;
                                });
                              }
                            },
                          ),
                          FilterChip(
                            label: const Text('Prévue'),
                            selected: planned,
                            onSelected: (v) => setState(() => planned = v),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.currency_exchange_rounded,
                              size: 18,
                            ),
                            label: Text(foreignCurrency ?? 'Autre devise'),
                            onPressed: () async {
                              final c = await _pickCurrency(
                                context,
                                acc?.currency,
                              );
                              if (c == null) return;
                              setState(
                                () => foreignCurrency = (c == acc?.currency)
                                    ? null
                                    : c,
                              );
                              _syncConverted();
                            },
                          ),
                        ],
                      ),
                      if (foreignCurrency != null) ...[
                        const SizedBox(height: 8),
                        AmountField(
                          controller: converted,
                          label: 'Débité sur le compte',
                          suffix: acc?.currency,
                        ),
                      ],
                      const SectionLabel('Catégorie'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in tops)
                            ChoiceChip(
                              avatar: Icon(
                                iconFor(c.icon),
                                size: 18,
                                color: s.readable(Color(c.color)),
                              ),
                              label: Text(c.name),
                              selected: categoryId == c.id,
                              onSelected: (_) => setState(
                                () => categoryId = categoryId == c.id
                                    ? null
                                    : c.id,
                              ),
                            ),
                          ActionChip(
                            avatar: Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: s.accent,
                            ),
                            label: const Text('Nouvelle catégorie'),
                            onPressed: () async {
                              final id = await showCategoryEditor(
                                context,
                                type: type,
                                compact: true,
                              );
                              if (id != null) {
                                await _loadCats();
                                setState(() => categoryId = id);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: note,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Note',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                _Keypad(onKey: _key, onDone: _save),
              ],
            ),
    );
  }

  String _dateLabel() {
    final today = dateOnly(DateTime.now());
    if (date == today) return "Aujourd'hui";
    if (date == addDays(today, -1)) return 'Hier';
    return formatShortDate(date);
  }
}

Future<String?> _pickCurrency(BuildContext context, String? accountCurrency) =>
    showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(
        children: [
          for (final code in commonCurrencies)
            ListTile(
              title: Text(code),
              trailing: code == accountCurrency
                  ? const Text('devise du compte')
                  : null,
              onTap: () => Navigator.pop(c, code),
            ),
        ],
      ),
    );

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey, required this.onDone});
  final void Function(String) onKey;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    const rows = [
      ['7', '8', '9', '÷'],
      ['4', '5', '6', '×'],
      ['1', '2', '3', '−'],
      [',', '0', '⌫', '+'],
    ];
    Widget key(String k) {
      final op = '÷×−+'.contains(k);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            button: true,
            label: switch (k) {
              '⌫' => 'Effacer',
              '÷' => 'Diviser',
              '×' => 'Multiplier',
              '−' => 'Moins',
              '+' => 'Plus',
              ',' => 'Virgule',
              _ => k,
            },
            child: Material(
              color: op
                  ? s.accent.withValues(alpha: 0.14)
                  : s.sheen.withValues(alpha: 0.05),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => onKey(k),
                onLongPress: k == '⌫' ? () => onKey('C') : null,
                child: SizedBox(
                  height: 50,
                  child: Center(
                    child: Text(
                      k,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: op ? s.accent : s.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: BoxDecoration(
        color: s.dark
            ? Colors.black.withValues(alpha: 0.25)
            : Colors.white.withValues(alpha: 0.5),
        border: Border(top: BorderSide(color: s.sheen.withValues(alpha: 0.08))),
      ),
      child: SafeArea(
        top: false,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final r in rows)
                      Row(children: [for (final k in r) key(k)]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(4),
                child: SizedBox(
                  width: 64,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    onPressed: onDone,
                    child: const Icon(
                      Icons.check_rounded,
                      size: 32,
                      semanticLabel: 'Enregistrer',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
