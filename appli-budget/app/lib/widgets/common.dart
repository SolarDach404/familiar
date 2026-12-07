import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/money.dart';
import '../core/period.dart';
import '../data/db.dart';
import '../data/repo.dart';
import '../theme/briefing_theme.dart';
import '../theme/icon_catalog.dart';
import '../theme/widgets.dart';

/// Page standard : fond aurore + Scaffold transparent.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.fab,
    this.bottom,
    this.leading,
  });
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? fab;
  final PreferredSizeWidget? bottom;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return AuroraBackground(
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: actions,
          bottom: bottom,
          leading: leading,
        ),
        floatingActionButton: fab,
        body: SafeArea(top: false, child: body),
      ),
    );
  }
}

/// Montant aligné (chiffres tabulaires), coloré selon le signe si demandé.
class AmountText extends StatelessWidget {
  const AmountText(
    this.cents,
    this.currency, {
    super.key,
    this.style,
    this.colored = false,
    this.showSign = false,
  });
  final int cents;
  final String currency;
  final TextStyle? style;
  final bool colored;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final base = style ?? Theme.of(context).textTheme.bodyLarge!;
    final color = !colored
        ? base.color
        : cents > 0
            ? s.ok
            : cents < 0
                ? s.danger
                : s.mute;
    return Text(
      formatMoney(cents, currency, showSign: showSign),
      style: base.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Ligne d'opération.
class TxTile extends StatelessWidget {
  const TxTile(this.v, {super.key, this.onTap, this.showDate = false});
  final TxView v;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final cat = v.category;
    final title = cat == null
        ? 'Sans catégorie'
        : v.parent == null
            ? cat.name
            : '${v.parent!.name} › ${cat.name}';
    final planned = v.tx.status == TxStatus.planned;
    final sub = [
      if (showDate) formatShortDate(v.tx.date),
      v.account.name,
      if (v.tx.note.isNotEmpty) v.tx.note.split('\n').first,
    ].join(' · ');
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: IconBadge(
        icon: cat == null ? Icons.help_outline_rounded : iconFor(cat.icon),
        color: Color(cat?.color ?? s.mute.toARGB32()),
        label: title,
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AmountText(v.signed, v.account.currency,
              colored: true,
              showSign: true,
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge!
                  .copyWith(fontWeight: FontWeight.w600)),
          if (planned)
            Text('prévue',
                style: TextStyle(color: s.accent, fontSize: 11, fontWeight: FontWeight.w600)),
          if (v.tx.originalCurrency != null && v.tx.originalAmount != null)
            Text(formatMoney(v.tx.originalAmount!, v.tx.originalCurrency!),
                style: TextStyle(color: s.mute, fontSize: 11)),
        ],
      ),
    );
  }
}

/// Liste d'opérations groupées par jour.
class TxDayList extends StatelessWidget {
  const TxDayList(this.items, {super.key, required this.onTap});
  final List<TxView> items;
  final void Function(TxView) onTap;

  @override
  Widget build(BuildContext context) {
    final groups = <DateTime, List<TxView>>{};
    for (final v in items) {
      groups.putIfAbsent(dateOnly(v.tx.date), () => []).add(v);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in groups.entries) ...[
          SectionLabel(formatDay(e.key)),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(children: [
              for (final v in e.value) TxTile(v, onTap: () => onTap(v)),
            ]),
          ),
        ],
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.icon = Icons.auto_awesome_rounded, this.action});
  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: s.accent),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: s.mute)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Barre « ‹ Décembre 2026 › » avec glissement.
class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key, required this.period, required this.onShift, this.onTapLabel});
  final Period period;
  final void Function(int) onShift;
  final VoidCallback? onTapLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Période précédente',
          onPressed: () => onShift(-1),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: TextButton(
            onPressed: onTapLabel,
            child: Text(period.label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        IconButton(
          tooltip: 'Période suivante',
          onPressed: () => onShift(1),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String body,
    {String ok = 'Confirmer', bool danger = false}) async {
  final s = context.bs;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: s.danger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Champ de saisie d'un montant (virgule acceptée).
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, this.label = 'Montant', this.suffix});
  final TextEditingController controller;
  final String label;
  final String? suffix;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]'))],
        decoration: InputDecoration(labelText: label, suffixText: suffix),
      );
}

/// Sélecteur de compte en feuille.
Future<Account?> pickAccount(BuildContext context, List<Account> accounts,
    {int? selected}) {
  return showModalBottomSheet<Account>(
    context: context,
    showDragHandle: true,
    builder: (c) => ListView(
      shrinkWrap: true,
      children: [
        for (final a in accounts)
          ListTile(
            leading: IconBadge(icon: iconFor(a.icon), color: Color(a.color), size: 36),
            title: Text(a.name),
            subtitle: Text(a.currency),
            trailing: a.id == selected ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.pop(c, a),
          ),
        const SizedBox(height: 16),
      ],
    ),
  );
}
