import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../data/providers.dart';
import 'widgets.dart';

String periodLabel(Period p) {
  switch (p.kind) {
    case PeriodKind.day:
      return longDate(p.start);
    case PeriodKind.week:
      return '${shortDate(p.start)} – ${shortDate(p.end)}';
    case PeriodKind.month:
      if (p.start.day == 1) {
        final m = monthName(p.start.month);
        return '${m[0].toUpperCase()}${m.substring(1)} ${p.start.year}';
      }
      return '${shortDate(p.start)} – ${shortDate(p.end)} ${p.end.year}';
    case PeriodKind.year:
      return '${p.start.year}';
    case PeriodKind.custom:
      return '${shortDate(p.start)} ${p.start.year} – ${shortDate(p.end)} ${p.end.year}';
  }
}

const periodKindLabels = {
  PeriodKind.day: 'Jour',
  PeriodKind.week: 'Semaine',
  PeriodKind.month: 'Mois',
  PeriodKind.year: 'Année',
  PeriodKind.custom: 'Période libre',
};

/// Sélecteur de période : flèches, glisser à gauche/droite (y compris vers le futur),
/// appui pour changer de type (jour, semaine, mois, année, libre).
class PeriodBar extends ConsumerWidget {
  const PeriodBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(periodProvider);
    final n = ref.read(periodProvider.notifier);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 150) return;
        n.shift(v < 0 ? 1 : -1);
      },
      child: Row(children: [
        IconButton(
          tooltip: 'Période précédente',
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () => n.shift(-1),
        ),
        Expanded(
          child: TextButton(
            onPressed: () => _pick(context, ref),
            onLongPress: n.reset,
            child: Text(periodLabel(p), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          ),
        ),
        IconButton(
          tooltip: 'Période suivante',
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: () => n.shift(1),
        ),
      ]),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final kind = await showModalBottomSheet<PeriodKind>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in periodKindLabels.entries)
            ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
          ListTile(
            leading: const Icon(Icons.today_rounded),
            title: const Text("Revenir à aujourd'hui"),
            onTap: () {
              ref.read(periodProvider.notifier).reset();
              Navigator.pop(c);
            },
          ),
        ]),
      ),
    );
    if (kind == null || !context.mounted) return;
    if (kind == PeriodKind.custom) {
      final p = ref.read(periodProvider);
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: DateTimeRange(start: p.start, end: p.end),
      );
      if (r != null) ref.read(periodProvider.notifier).setCustom(r.start, r.end);
    } else {
      ref.read(periodProvider.notifier).setKind(kind);
    }
  }
}
