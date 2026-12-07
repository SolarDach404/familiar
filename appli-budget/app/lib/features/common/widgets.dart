import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/database.dart';
import '../../theme/contrast.dart';
import '../../theme/familiar_theme.dart';
import '../categories/icon_catalog.dart';

/// Montant aligné (chiffres tabulaires), vert/rouge selon le sens si [colored].
class MoneyText extends StatelessWidget {
  const MoneyText(this.money, {super.key, this.style, this.colored = false, this.signed = false});
  final Money money;
  final TextStyle? style;
  final bool colored;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final ext = context.familiar;
    final base = style ?? DefaultTextStyle.of(context).style;
    final color = !colored || money.isZero ? null : (money.isNegative ? ext.negative : ext.positive);
    return Text(
      format(money, signed: signed),
      style: ext.money(base).copyWith(color: color),
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
    );
  }
}

/// Pastille ronde d'une catégorie (icône + couleur ajustée pour rester lisible sur le thème).
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({super.key, this.category, this.size = 40, this.iconKey, this.color});
  final Category? category;
  final double size;
  final String? iconKey;
  final int? color;

  @override
  Widget build(BuildContext context) {
    final ext = context.familiar;
    final raw = Color(color ?? category?.color ?? 0xFF9E9E9E);
    final c = readableOn(raw, ext.bg2, min: 3.0, also: [ext.bg]);
    return Semantics(
      label: category?.name ?? 'Sans catégorie',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.withValues(alpha: .18), shape: BoxShape.circle),
        child: Icon(
          category == null && iconKey == null ? Icons.help_outline_rounded : iconFor(iconKey ?? category!.icon),
          color: c,
          size: size * .55,
        ),
      ),
    );
  }
}

/// Couleur de catégorie lisible sur le thème courant (graphiques).
Color categoryColor(BuildContext context, int? argb) {
  final ext = context.familiar;
  return readableOn(Color(argb ?? 0xFF9E9E9E), ext.bg2, min: 3.0, also: [ext.bg]);
}

/// Titre de section discret.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(children: [
        Expanded(
          child: Text(text.toUpperCase(),
              style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant, letterSpacing: 1.2)),
        ),
        ?trailing,
      ]),
    );
  }
}

/// Message quand une liste est vide.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 48, color: t.colorScheme.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ]),
    );
  }
}

const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const _monthsLong = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre', //
];
const _days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String longDate(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_monthsLong[d.month - 1]} ${d.year}';
String monthName(int m) => _monthsLong[m - 1];

Future<bool> confirm(BuildContext context, String title, String message,
        {String ok = 'Confirmer', String cancel = 'Annuler'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));
