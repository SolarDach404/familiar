import 'package:intl/intl.dart';

enum PeriodKind { day, week, month, year, custom }

extension PeriodKindLabel on PeriodKind {
  String get label => switch (this) {
        PeriodKind.day => 'Jour',
        PeriodKind.week => 'Semaine',
        PeriodKind.month => 'Mois',
        PeriodKind.year => 'Année',
        PeriodKind.custom => 'Période libre',
      };
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Intervalle [start ; end[ en dates locales.
class Period {
  const Period(this.kind, this.start, this.end, {this.monthStartDay = 1});

  final PeriodKind kind;
  final DateTime start;
  final DateTime end; // exclu
  final int monthStartDay;

  /// Période contenant [ref]. [monthStartDay] : jour de début du « mois »
  /// (ex. jour de la paie), entre 1 et 28.
  factory Period.containing(PeriodKind kind, DateTime ref,
      {int monthStartDay = 1, int weekStart = DateTime.monday}) {
    final d = dateOnly(ref);
    switch (kind) {
      case PeriodKind.day:
        return Period(kind, d, DateTime(d.year, d.month, d.day + 1));
      case PeriodKind.week:
        final delta = (d.weekday - weekStart) % 7;
        final s = DateTime(d.year, d.month, d.day - delta);
        return Period(kind, s, DateTime(s.year, s.month, s.day + 7));
      case PeriodKind.month:
      case PeriodKind.custom:
        final msd = monthStartDay.clamp(1, 28);
        var s = DateTime(d.year, d.month, msd);
        if (d.isBefore(s)) s = DateTime(d.year, d.month - 1, msd);
        return Period(PeriodKind.month, s, DateTime(s.year, s.month + 1, msd),
            monthStartDay: msd);
      case PeriodKind.year:
        return Period(kind, DateTime(d.year), DateTime(d.year + 1));
    }
  }

  factory Period.range(DateTime from, DateTime toInclusive) => Period(
      PeriodKind.custom,
      dateOnly(from),
      dateOnly(toInclusive).add(const Duration(days: 1)));

  /// Période décalée de [n] crans (n peut être négatif ou futur).
  Period shift(int n) {
    switch (kind) {
      case PeriodKind.day:
        final s = DateTime(start.year, start.month, start.day + n);
        return Period(kind, s, DateTime(s.year, s.month, s.day + 1));
      case PeriodKind.week:
        final s = DateTime(start.year, start.month, start.day + 7 * n);
        return Period(kind, s, DateTime(s.year, s.month, s.day + 7));
      case PeriodKind.month:
        final s = DateTime(start.year, start.month + n, monthStartDay);
        return Period(kind, s, DateTime(s.year, s.month + 1, monthStartDay),
            monthStartDay: monthStartDay);
      case PeriodKind.year:
        return Period(kind, DateTime(start.year + n), DateTime(start.year + n + 1));
      case PeriodKind.custom:
        final days = end.difference(start).inDays;
        final s = DateTime(start.year, start.month, start.day + days * n);
        return Period(kind, s, DateTime(s.year, s.month, s.day + days));
    }
  }

  Period get previous => shift(-1);

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  int get days => end.difference(start).inDays;

  String get label {
    switch (kind) {
      case PeriodKind.day:
        return _cap(DateFormat('EEEE d MMMM yyyy', 'fr').format(start));
      case PeriodKind.week:
        return '${DateFormat('d MMM', 'fr').format(start)} – '
            '${DateFormat('d MMM yyyy', 'fr').format(lastDay)}';
      case PeriodKind.month:
        if (monthStartDay == 1) {
          return _cap(DateFormat('MMMM yyyy', 'fr').format(start));
        }
        return '${DateFormat('d MMM', 'fr').format(start)} – '
            '${DateFormat('d MMM yyyy', 'fr').format(lastDay)}';
      case PeriodKind.year:
        return '${start.year}';
      case PeriodKind.custom:
        return '${DateFormat('d MMM yyyy', 'fr').format(start)} – '
            '${DateFormat('d MMM yyyy', 'fr').format(lastDay)}';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Period &&
      other.kind == kind &&
      other.start == start &&
      other.end == end;
  @override
  int get hashCode => Object.hash(kind, start, end);
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String formatDay(DateTime d) => _cap(DateFormat('EEEE d MMMM', 'fr').format(d));
String formatShortDate(DateTime d) => DateFormat('d MMM yyyy', 'fr').format(d);
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
