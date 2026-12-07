import 'package:budget/features/currencies/online_rates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('taux BCE : seuls les codes devise partent, taux lus sans double', () async {
    late Uri seen;
    final client = MockClient((req) async {
      seen = req.url;
      return http.Response('{"amount":1.0,"base":"EUR","date":"2026-12-04","rates":{"USD":1.0825,"GBP":0.8571}}', 200);
    });
    final r = await fetchEcbRates('EUR', {'USD', 'GBP', 'EUR', 'bad'}, client: client);
    expect(seen.host, 'api.frankfurter.app');
    expect(seen.queryParameters, {'from': 'EUR', 'to': 'USD,GBP'});
    expect(r['USD']!.e8, 108250000);
    expect(r['GBP']!.toString(), '0.8571');
    expect(onlineFlavor, isFalse);
  });
}
