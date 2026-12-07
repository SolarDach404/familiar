import 'dart:convert';

/// Plage horaire du thème automatique : à partir de [from] (`HH:mm`),
/// le thème [themeId] s'applique.
class AutoThemeSlot {
  const AutoThemeSlot({required this.from, required this.themeId});

  final String from;
  final String themeId;

  AutoThemeSlot copyWith({String? from, String? themeId}) =>
      AutoThemeSlot(from: from ?? this.from, themeId: themeId ?? this.themeId);

  Map<String, Object?> toJson() => {'from': from, 'v': themeId};

  static AutoThemeSlot? fromJson(Object? j) {
    if (j is! Map) return null;
    final f = j['from'], v = j['v'] ?? j['themeId'];
    if (f is! String || v is! String) return null;
    return AutoThemeSlot(from: f, themeId: v);
  }

  @override
  bool operator ==(Object other) => other is AutoThemeSlot && other.from == from && other.themeId == themeId;

  @override
  int get hashCode => Object.hash(from, themeId);
}

/// Réglages « Thème automatique selon l'heure » (clé `autoTheme` du
/// tableau de bord) : activé, fondu en secondes, plages (8 au plus).
class AutoThemeConfig {
  const AutoThemeConfig({this.on = false, this.fade = 1.5, this.slots = defaultSlots});

  static const int maxSlots = 8;
  static const double maxFade = 10;

  /// Plages par défaut du tableau de bord.
  static const List<AutoThemeSlot> defaultSlots = [
    AutoThemeSlot(from: '07:00', themeId: 'papier'),
    AutoThemeSlot(from: '18:00', themeId: 'braise'),
    AutoThemeSlot(from: '22:00', themeId: 'tty'),
  ];

  final bool on;

  /// Durée du fondu, en secondes (0 à 10).
  final double fade;
  final List<AutoThemeSlot> slots;

  Duration get fadeDuration => Duration(milliseconds: (fade * 1000).round());

  AutoThemeConfig copyWith({bool? on, double? fade, List<AutoThemeSlot>? slots}) =>
      AutoThemeConfig(on: on ?? this.on, fade: fade ?? this.fade, slots: slots ?? this.slots);

  String encode() => jsonEncode({'on': on, 'fade': fade, 'slots': slots.map((s) => s.toJson()).toList()});

  static AutoThemeConfig decode(String? raw) {
    if (raw == null) return const AutoThemeConfig();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return const AutoThemeConfig();
      final slots = j['slots'] is List
          ? (j['slots'] as List).map(AutoThemeSlot.fromJson).whereType<AutoThemeSlot>().take(maxSlots).toList()
          : defaultSlots;
      final fade = j['fade'] is num ? (j['fade'] as num).toDouble().clamp(0, maxFade).toDouble() : 1.5;
      return AutoThemeConfig(on: j['on'] == true, fade: fade, slots: slots);
    } on FormatException {
      return const AutoThemeConfig();
    }
  }
}

final RegExp _hhmm = RegExp(r'^\d\d:\d\d$');

/// `HH:mm` de [t].
String hhmmOf(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Port de `slotNow()` (features.js) : la plage dont l'heure de début est la
/// plus tardive ≤ [now] ; avant la première plage du jour, on reste sur la
/// dernière plage de la veille. `null` s'il n'y a aucune plage valide.
AutoThemeSlot? slotAt(List<AutoThemeSlot> slots, DateTime now) {
  // Tri stable (comme en JS) : à heure égale, l'ordre de saisie est gardé.
  final idx = List<int>.generate(slots.length, (i) => i).where((i) => _hhmm.hasMatch(slots[i].from)).toList()
    ..sort((a, b) {
      final c = slots[a].from.compareTo(slots[b].from);
      return c != 0 ? c : a.compareTo(b);
    });
  final s = [for (final i in idx) slots[i]];
  if (s.isEmpty) return null;
  final n = hhmmOf(now);
  for (final x in s.reversed) {
    if (x.from.compareTo(n) <= 0) return x;
  }
  return s.last;
}
