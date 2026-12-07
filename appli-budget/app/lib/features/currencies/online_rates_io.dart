import 'dart:convert';
import 'dart:io';

/// Taux BCE via l'API publique Frankfurter (sans clé, sans compte).
/// Seuls les codes devise sont envoyés. Renvoie des taux en millionièmes.
Future<Map<String, int>> fetchRates(String base, List<String> symbols) async {
  const online = bool.fromEnvironment('ONLINE');
  if (!online) throw UnsupportedError('Version hors ligne : pas d\'accès Internet.');
  final uri = Uri.https('api.frankfurter.dev', '/v1/latest', {
    'base': base,
    if (symbols.isNotEmpty) 'symbols': symbols.join(','),
  });
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(uri);
    final res = await req.close();
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final body = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
    final rates = (body['rates'] as Map).cast<String, num>();
    // Frontière : nombre à virgule de l'API → entier en millionièmes.
    return {for (final e in rates.entries) e.key: (e.value * 1000000).round()};
  } finally {
    client.close();
  }
}
