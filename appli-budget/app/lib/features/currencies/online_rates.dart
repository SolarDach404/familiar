import 'dart:convert';

import 'package:flutter/services.dart' show appFlavor;
import 'package:http/http.dart' as http;

import '../../core/money.dart';

/// Vrai seulement dans la version « online » (seule à avoir la permission INTERNET).
bool get onlineFlavor => appFlavor == 'online';

/// Taux BCE via l'API publique sans clé Frankfurter. N'envoie QUE des codes devise.
/// Renvoie, pour chaque devise demandée, le taux « 1 [base] = x devise ».
Future<Map<String, Rate>> fetchEcbRates(String base, Set<String> symbols, {http.Client? client}) async {
  final wanted = symbols.where((s) => s != base && RegExp(r'^[A-Z]{3}$').hasMatch(s)).toSet();
  if (wanted.isEmpty || !RegExp(r'^[A-Z]{3}$').hasMatch(base)) return const {};
  final uri = Uri.https('api.frankfurter.app', '/latest', {'from': base, 'to': wanted.join(',')});
  final c = client ?? http.Client();
  try {
    final res = await c.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('Service de taux indisponible (${res.statusCode})');
    final rates = (jsonDecode(res.body) as Map<String, dynamic>)['rates'] as Map<String, dynamic>;
    // Le JSON donne des nombres décimaux : on les relit en texte pour ne pas passer par un double dans les calculs.
    final raw = RegExp(r'"([A-Z]{3})"\s*:\s*([0-9.]+)').allMatches(res.body);
    final out = <String, Rate>{};
    for (final m in raw) {
      if (rates.containsKey(m.group(1))) out[m.group(1)!] = Rate.parse(m.group(2)!);
    }
    return out;
  } finally {
    if (client == null) c.close();
  }
}
