import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../categories/icon_catalog.dart';
import '../common/widgets.dart';
import '../reports/stats.dart' show openingBalanceNote;

const _accountIcons = ['account_balance_wallet', 'account_balance', 'credit_card', 'payments', 'savings', 'wallet', 'public'];

/// Comptes : solde de chacun, total, archivage, compte exclu du total.
class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});
  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allAccountsProvider).value ?? const <Account>[];
    final bals = ref.watch(balancesProvider).value ?? const <int, int>{};
    final list = all.where((a) => _archived || !a.archived).toList();
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Comptes'), actions: [
        IconButton(
          tooltip: 'Nouveau virement',
          icon: const Icon(Icons.swap_horiz_rounded),
          onPressed: () => context.push('/transfer'),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editAccount(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouveau compte'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
        if (list.isEmpty) const EmptyState(icon: Icons.account_balance_wallet_rounded, text: 'Aucun compte'),
        for (final a in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              onTap: () => editAccount(context, ref, account: a),
              child: ListTile(
                leading: CategoryAvatar(iconKey: a.icon, color: a.color, size: 40),
                title: Row(children: [
                  Flexible(child: Text(a.name, overflow: TextOverflow.ellipsis)),
                  if (a.favorite) Icon(Icons.star_rounded, size: 16, color: t.colorScheme.primary, semanticLabel: 'favori'),
                ]),
                subtitle: Text([
                  a.currency,
                  if (!a.includeInTotal) 'hors total',
                  if (a.archived) 'archivé',
                ].join(' · ')),
                trailing: MoneyText(Money(bals[a.id] ?? 0, a.currency), colored: true,
                    style: t.textTheme.titleMedium),
              ),
            ),
          ),
        if (all.any((a) => a.archived))
          SwitchListTile(title: const Text('Afficher les comptes archivés'), value: _archived, onChanged: (v) => setState(() => _archived = v)),
      ]),
    );
  }
}

/// Fiche de création / modification d'un compte.
Future<void> editAccount(BuildContext context, WidgetRef ref, {Account? account}) async {
  final name = TextEditingController(text: account?.name ?? '');
  final currency = TextEditingController(text: account?.currency ?? ref.read(mainCurrencyProvider));
  final note = TextEditingController(text: account?.note ?? '');
  final opening = TextEditingController();
  var icon = account?.icon ?? 'account_balance_wallet';
  var inTotal = account?.includeInTotal ?? true;
  var favorite = account?.favorite ?? false;
  var archived = account?.archived ?? false;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(account == null ? 'Nouveau compte' : 'Modifier le compte', style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextField(controller: name, autofocus: account == null, decoration: const InputDecoration(labelText: 'Nom')),
              const SizedBox(height: 12),
              TextField(
                controller: currency,
                enabled: account == null,
                textCapitalization: TextCapitalization.characters,
                maxLength: 3,
                decoration: const InputDecoration(labelText: 'Devise (EUR, USD…)', helperText: 'Non modifiable ensuite'),
              ),
              if (account == null)
                TextField(
                  controller: opening,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Solde actuel (facultatif)', hintText: '0,00'),
                ),
              Wrap(spacing: 6, children: [
                for (final k in _accountIcons)
                  IconButton(
                    tooltip: k,
                    isSelected: icon == k,
                    onPressed: () => set(() => icon = k),
                    icon: Icon(iconFor(k)),
                  ),
              ]),
              SwitchListTile(title: const Text('Inclus dans le solde total'), value: inTotal, onChanged: (v) => set(() => inTotal = v)),
              SwitchListTile(title: const Text('Compte favori (par défaut)'), value: favorite, onChanged: (v) => set(() => favorite = v)),
              if (account != null)
                SwitchListTile(title: const Text('Archivé'), value: archived, onChanged: (v) => set(() => archived = v)),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
              if (account != null)
                TextButton(
                  onPressed: () async {
                    final deleted = await ref.read(repositoryProvider).deleteAccountIfEmpty(account.id);
                    if (!c.mounted) return;
                    if (deleted) {
                      Navigator.pop(c, false);
                    } else {
                      toast(c, 'Ce compte a des opérations : archive-le plutôt.');
                    }
                  },
                  child: const Text('Supprimer (seulement si vide)'),
                ),
            ]),
          ),
        ),
      ),
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  final repo = ref.read(repositoryProvider);
  if (favorite) {
    for (final a in await repo.accounts()) {
      if (a.favorite && a.id != account?.id) await repo.updateAccount(a.copyWith(favorite: false));
    }
  }
  if (account == null) {
    final cur = currency.text.trim().toUpperCase();
    final id = await repo.addAccount(AccountsCompanion.insert(
      name: name.text.trim(),
      icon: Value(icon),
      currency: Value(isCurrencyCode(cur) ? cur : 'EUR'),
      includeInTotal: Value(inTotal),
      favorite: Value(favorite),
      note: Value(note.text.trim()),
    ));
    // Solde de départ = une opération sans catégorie, datée d'aujourd'hui.
    var start = 0;
    try {
      start = opening.text.trim().isEmpty ? 0 : parseCents(opening.text);
    } on FormatException {
      start = 0;
    }
    if (start != 0) {
      await repo.addTransaction(TransactionsCompanion.insert(
        type: start < 0 ? TxType.expense : TxType.income,
        accountId: id,
        amount: start.abs(),
        day: dayKey(today()),
        note: const Value(openingBalanceNote),
      ));
    }
  } else {
    await repo.updateAccount(account.copyWith(
      name: name.text.trim(),
      icon: icon,
      includeInTotal: inTotal,
      favorite: favorite,
      archived: archived,
      note: note.text.trim(),
    ));
  }
}
