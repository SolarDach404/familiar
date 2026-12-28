import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calc.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/familiar_theme.dart';
import '../budgets/budget_alerts.dart';
import '../categories/category_edit_sheet.dart';
import '../common/widgets.dart';

/// Ajout rapide : 1) montant au clavier (+ − × ÷), 2) toucher une catégorie = enregistré.
/// Compte, date, note et « prévue » sont facultatifs. Sert aussi à modifier une opération.
class QuickAddScreen extends ConsumerStatefulWidget {
  const QuickAddScreen({super.key, this.initialType = TxType.expense, this.editing});
  final TxType initialType;
  final Txn? editing;

  @override
  ConsumerState<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends ConsumerState<QuickAddScreen> {
  late TxType _type = widget.editing?.type ?? widget.initialType;
  // En modification : on repart du montant SAISI (devise d'origine s'il y en a une), pas du montant converti.
  late String _expr = widget.editing == null
      ? ''
      : format(Money(widget.editing!.originalAmount ?? widget.editing!.amount, 'EUR'), symbol: false).trim();
  late int? _accountId = widget.editing?.accountId;
  late int? _categoryId = widget.editing?.categoryId;
  late DateTime _day = widget.editing == null ? today() : parseDay(widget.editing!.day);
  late bool _planned = widget.editing?.status == TxStatus.planned;
  late final TextEditingController _note = TextEditingController(text: widget.editing?.note ?? '');
  late String? _foreignCurrency = widget.editing?.originalCurrency;
  List<Category> _ordered = const [];
  bool _saving = false; // évite un double enregistrement (double tap)

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    final list = await ref.read(categoryRepositoryProvider).mostUsed(_type);
    if (mounted) setState(() => _ordered = list);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int? get _cents {
    try {
      final v = evalCents(_expr);
      return v > 0 ? v : null;
    } on FormatException {
      return null;
    }
  }

  void _key(String k) {
    setState(() {
      if (k == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (k == 'C') {
        _expr = '';
      } else if ('+−×÷'.contains(k)) {
        if (_expr.isEmpty) return;
        if ('+−×÷'.contains(_expr[_expr.length - 1])) _expr = _expr.substring(0, _expr.length - 1);
        _expr += k;
      } else if (k == ',') {
        final last = _expr.split(RegExp('[+−×÷]')).last;
        if (!last.contains(',')) _expr += last.isEmpty ? '0,' : ',';
      } else {
        final last = _expr.split(RegExp('[+−×÷]')).last;
        final dec = last.indexOf(',');
        if (dec >= 0 && last.length - dec > 2) return; // 2 décimales max
        _expr += k;
      }
    });
  }

  Future<void> _save({int? categoryId}) async {
    if (_saving) return;
    _saving = true;
    try {
      await _doSave(categoryId: categoryId);
    } finally {
      _saving = false;
    }
  }

  Future<void> _doSave({int? categoryId}) async {
    final cents = _cents;
    if (cents == null) {
      toast(context, "Tape d'abord un montant");
      return;
    }
    final accounts = ref.read(accountsProvider).value ?? const <Account>[];
    if (accounts.isEmpty) {
      toast(context, "Crée d'abord un compte (menu Plus › Comptes)");
      return;
    }
    final account = accounts.firstWhere((a) => a.id == _accountId,
        orElse: () => accounts.firstWhere((a) => a.favorite, orElse: () => accounts.first));
    final repo = ref.read(repositoryProvider);
    var amount = cents;
    int? origAmount;
    String? origCur;
    final e = widget.editing;
    final sameForeign = e != null &&
        e.originalCurrency != null &&
        e.originalCurrency == _foreignCurrency &&
        e.originalAmount == cents &&
        e.accountId == account.id;
    if (sameForeign) {
      // Montant et devise inchangés : on garde la conversion d'origine (pas de nouveau taux).
      amount = e.amount;
      origAmount = e.originalAmount;
      origCur = e.originalCurrency;
    } else if (_foreignCurrency != null && _foreignCurrency != account.currency) {
      final rate = await repo.rate(_foreignCurrency!, account.currency);
      if (rate == null) {
        if (mounted) toast(context, 'Aucun taux $_foreignCurrency → ${account.currency} : ajoute-le dans Devises');
        return;
      }
      origAmount = cents;
      origCur = _foreignCurrency;
      amount = rate.apply(cents);
    }
    final cat = categoryId ?? _categoryId;
    if (e == null) {
      await repo.addTransaction(TransactionsCompanion.insert(
        type: _type,
        accountId: account.id,
        categoryId: Value(cat),
        amount: amount,
        originalAmount: Value(origAmount),
        originalCurrency: Value(origCur),
        day: dayKey(_day),
        note: Value(_note.text.trim()),
        status: Value(_planned ? TxStatus.planned : TxStatus.paid),
      ));
    } else {
      await repo.updateTransaction(e.copyWith(
        type: _type,
        accountId: account.id,
        categoryId: Value(cat),
        amount: amount,
        originalAmount: Value(origAmount),
        originalCurrency: Value(origCur),
        day: dayKey(_day),
        note: _note.text.trim(),
        status: _planned ? TxStatus.planned : TxStatus.paid,
      ));
    }
    if (!mounted) return;
    if (_type == TxType.expense && cat != null) await checkBudgetAlert(ref, cat);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _newCategory() async {
    final id = await showCategoryEditor(context, type: _type);
    if (id == null) return;
    await _loadOrder();
    setState(() => _categoryId = id);
    if (_cents != null) await _save(categoryId: id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final account = accounts.where((a) => a.id == _accountId).firstOrNull ??
        accounts.where((a) => a.favorite).firstOrNull ??
        accounts.firstOrNull;
    final String currency = _foreignCurrency ?? account?.currency ?? ref.watch(mainCurrencyProvider);
    final cents = _cents;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing == null ? 'Nouvelle opération' : "Modifier l'opération"),
        actions: [
          if (widget.editing != null)
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                if (await confirm(context, 'Supprimer ?', 'Cette opération sera supprimée.', ok: 'Supprimer')) {
                  await ref.read(repositoryProvider).deleteTransaction(widget.editing!.id);
                  if (context.mounted) Navigator.pop(context, true);
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(value: TxType.expense, label: Text('Dépense'), icon: Icon(Icons.remove_rounded)),
                ButtonSegment(value: TxType.income, label: Text('Revenu'), icon: Icon(Icons.add_rounded)),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() {
                  _type = s.first;
                  _categoryId = null;
                });
                _loadOrder();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Column(children: [
              Semantics(
                liveRegion: true,
                label: 'Montant',
                child: FittedBox(
                  child: Text(
                    cents == null ? (_expr.isEmpty ? '0' : _expr) : format(Money(cents, currency)),
                    style: context.familiar.money(t.textTheme.displaySmall!).copyWith(
                        color: _type == TxType.expense ? context.familiar.negative : context.familiar.positive),
                  ),
                ),
              ),
              if (_expr.contains(RegExp('[+−×÷]')))
                Text(_expr, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              _chip(Icons.account_balance_wallet_rounded, account?.name ?? 'Compte', _pickAccount),
              _chip(Icons.event_rounded, _day == today() ? "Aujourd'hui" : shortDate(_day), _pickDate),
              FilterChip(
                label: const Text('Prévue'),
                selected: _planned,
                onSelected: (v) => setState(() => _planned = v),
              ),
              const SizedBox(width: 6),
              _chip(Icons.currency_exchange_rounded, currency, _pickCurrency),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: _note,
              decoration: const InputDecoration(hintText: 'Note (facultatif)', isDense: true),
              maxLines: 2,
              minLines: 1,
            ),
          ),
          Expanded(child: _categoryGrid()),
          _keypad(),
        ]),
      ),
    );
  }

  Widget _chip(IconData icon, String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: onTap),
      );

  Widget _categoryGrid() {
    final cats = _ordered.where((c) => !c.archived).toList();
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 92, mainAxisExtent: 84),
      itemCount: cats.length + 2,
      itemBuilder: (c, i) {
        if (i == cats.length) {
          return _catTile(null, 'Sans catégorie', selected: _categoryId == null && widget.editing != null, onTap: () {
            setState(() => _categoryId = null);
            if (_cents != null) _save(categoryId: null);
          });
        }
        if (i == cats.length + 1) {
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _newCategory,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.add_circle_outline_rounded, size: 34),
              const SizedBox(height: 4),
              Text('Nouvelle\ncatégorie', textAlign: TextAlign.center, maxLines: 2, style: Theme.of(c).textTheme.labelSmall),
            ]),
          );
        }
        final cat = cats[i];
        return _catTile(cat, cat.name, selected: _categoryId == cat.id, onTap: () {
          setState(() => _categoryId = cat.id);
          if (_cents != null) _save(categoryId: cat.id);
        });
      },
    );
  }

  Widget _catTile(Category? cat, String label, {required bool selected, required VoidCallback onTap}) {
    final t = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        decoration: selected
            ? BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: t.colorScheme.primary, width: 2))
            : null,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          CategoryAvatar(category: cat, size: 40),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.textTheme.labelSmall),
        ]),
      ),
    );
  }

  Widget _keypad() {
    const rows = [
      ['7', '8', '9', '÷'],
      ['4', '5', '6', '×'],
      ['1', '2', '3', '−'],
      [',', '0', '⌫', '+'],
    ];
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(children: [
        for (final r in rows)
          Row(children: [
            for (final k in r)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Semantics(
                    button: true,
                    label: switch (k) { '⌫' => 'Effacer', '÷' => 'diviser', '×' => 'multiplier', '−' => 'moins', '+' => 'plus', _ => k },
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: t.colorScheme.onSurface.withValues(alpha: .08),
                        foregroundColor: '+−×÷'.contains(k) ? t.colorScheme.secondary : t.colorScheme.onSurface,
                      ),
                      onPressed: () => _key(k),
                      onLongPress: k == '⌫' ? () => _key('C') : null,
                      child: ExcludeSemantics(child: Text(k, style: const TextStyle(fontSize: 22))),
                    ),
                  ),
                ),
              ),
          ]),
        const SizedBox(height: 4),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _cents == null ? null : () => _save(),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Enregistrer'),
        ),
      ]),
    );
  }

  Future<void> _pickAccount() async {
    final accounts = ref.read(accountsProvider).value ?? const <Account>[];
    final id = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final a in accounts)
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_rounded),
              title: Text(a.name),
              trailing: Text(a.currency),
              onTap: () => Navigator.pop(c, a.id),
            ),
        ]),
      ),
    );
    if (id != null) setState(() => _accountId = id);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d != null) {
      setState(() {
        _day = d;
        if (d.isAfter(today())) _planned = true;
      });
    }
  }

  Future<void> _pickCurrency() async {
    final ctrl = TextEditingController(text: _foreignCurrency ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("Devise de saisie"),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          maxLength: 3,
          decoration: const InputDecoration(hintText: 'ex. USD (vide = devise du compte)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text('Devise du compte')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim().toUpperCase()), child: const Text('OK')),
        ],
      ),
    );
    if (v != null) setState(() => _foreignCurrency = isCurrencyCode(v) ? v : null);
  }
}
