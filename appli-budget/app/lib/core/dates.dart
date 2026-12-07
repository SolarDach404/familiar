/// Dates « jour » (sans heure) au format texte `YYYY-MM-DD`, et périodes.
library;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Ajoute des mois en restant dans le mois cible (31 janv. + 1 mois = 28/29 févr.).
DateTime addMonths(DateTime d, int n, {int? day}) {
  final first = DateTime(d.year, d.month + n, 1);
  final last = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, (day ?? d.day).clamp(1, last));
}

enum PeriodKind { day, week, month, year, custom }

/// Période inclusive [start, end] (jours).
class Period {
  const Period(this.kind, this.start, this.end);

  final PeriodKind kind;
  final DateTime start;
  final DateTime end;

  String get startKey => dayKey(start);
  String get endKey => dayKey(end);

  int get days => end.difference(start).inDays + 1;

  bool contains(DateTime d) => !d.isBefore(start) && !d.isAfter(end);

  /// La période qui contient [ref].
  ///
  /// [monthStartDay] : jour de début du mois personnalisé (ex. 25 = jour de paie).
  /// [weekStart] : 1 = lundi.
  static Period around(PeriodKind kind, DateTime ref, {int monthStartDay = 1, int weekStart = 1}) {
    final d = DateTime(ref.year, ref.month, ref.day);
    switch (kind) {
      case PeriodKind.day:
        return Period(kind, d, d);
      case PeriodKind.week:
        final s = addDays(d, -((d.weekday - weekStart) % 7));
        return Period(kind, s, addDays(s, 6));
      case PeriodKind.month:
        return customMonth(d, monthStartDay);
      case PeriodKind.year:
        return Period(kind, DateTime(d.year, 1, 1), DateTime(d.year, 12, 31));
      case PeriodKind.custom:
        return Period(kind, d, d);
    }
  }

  /// Mois qui commence le jour [startDay] (1 = mois civil).
  static Period customMonth(DateTime d, int startDay) {
    if (startDay <= 1) {
      return Period(PeriodKind.month, DateTime(d.year, d.month, 1), DateTime(d.year, d.month + 1, 0));
    }
    final thisStart = addMonths(DateTime(d.year, d.month, 1), 0, day: startDay);
    final start = d.isBefore(thisStart) ? addMonths(DateTime(d.year, d.month, 1), -1, day: startDay) : thisStart;
    final nextStart = addMonths(DateTime(start.year, start.month, 1), 1, day: startDay);
    return Period(PeriodKind.month, start, addDays(nextStart, -1));
  }

  /// Période suivante (n = 1) ou précédente (n = −1). Les mois futurs sont permis.
  Period shift(int n, {int monthStartDay = 1}) {
    switch (kind) {
      case PeriodKind.day:
        return Period(kind, addDays(start, n), addDays(end, n));
      case PeriodKind.week:
        return Period(kind, addDays(start, 7 * n), addDays(end, 7 * n));
      case PeriodKind.month:
        final ref = monthStartDay <= 1 ? addMonths(start, n, day: 1) : addMonths(start, n, day: monthStartDay);
        return customMonth(ref, monthStartDay);
      case PeriodKind.year:
        return Period(kind, DateTime(start.year + n, 1, 1), DateTime(start.year + n, 12, 31));
      case PeriodKind.custom:
        final len = days;
        return Period(kind, addDays(start, len * n), addDays(end, len * n));
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Period && other.kind == kind && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(kind, start, end);

  @override
  String toString() => 'Period($kind, $startKey → $endKey)';
}
