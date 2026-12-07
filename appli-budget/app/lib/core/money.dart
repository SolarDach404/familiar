// L'argent est TOUJOURS un entier de centimes + un code devise. Jamais de double.

/// Nombre de décimales par devise (ISO 4217). Par défaut : 2.
const _decimals = <String, int>{
  'JPY': 0, 'KRW': 0, 'XOF': 0, 'XAF': 0, 'XPF': 0, 'CLP': 0, 'ISK': 0,
  'VND': 0, 'BHD': 3, 'KWD': 3, 'TND': 3, 'JOD': 3, 'OMR': 3,
};

const currencySymbols = <String, String>{
  'EUR': '€', 'USD': '\$', 'GBP': '£', 'CHF': 'CHF', 'JPY': '¥', 'CAD': '\$CA',
  'MAD': 'MAD', 'XOF': 'FCFA', 'XPF': 'F', 'TND': 'DT', 'DZD': 'DA',
};

/// Devises proposées dans les listes.
const commonCurrencies = [
  'EUR', 'USD', 'GBP', 'CHF', 'CAD', 'JPY', 'MAD', 'TND', 'DZD', 'XOF', 'XPF',
  'AUD', 'CNY', 'SEK', 'NOK', 'DKK', 'PLN', 'CZK', 'HUF', 'RON', 'TRY', 'BRL',
];

int currencyDecimals(String code) => _decimals[code] ?? 2;

/// Formate des centimes en texte français : `1234567` → `12 345,67 €`.
/// Espace fine insécable comme séparateur de milliers.
String formatMoney(int cents, String currency,
    {bool showSign = false, bool showCurrency = true}) {
  final dec = currencyDecimals(currency);
  final neg = cents < 0;
  var abs = cents.abs();
  // Montants internes toujours en centièmes : on adapte à la devise.
  String digits;
  if (dec == 2) {
    final units = abs ~/ 100, frac = abs % 100;
    digits = '${_group(units)},${frac.toString().padLeft(2, '0')}';
  } else if (dec == 0) {
    final units = roundHalfUp(abs, 100);
    digits = _group(units);
  } else {
    abs = abs * 10; // millièmes
    final units = abs ~/ 1000, frac = abs % 1000;
    digits = '${_group(units)},${frac.toString().padLeft(3, '0')}';
  }
  final sign = neg ? '−' : (showSign && cents > 0 ? '+' : '');
  final sym = currencySymbols[currency] ?? currency;
  return showCurrency ? '$sign$digits $sym' : '$sign$digits';
}

String _group(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// Division entière arrondie au plus proche, demi vers le haut (en valeur absolue).
int roundHalfUp(int numerator, int denominator) {
  assert(denominator > 0);
  final neg = numerator < 0;
  final q = (numerator.abs() * 2 + denominator) ~/ (denominator * 2);
  return neg ? -q : q;
}

/// Taux de change stocké en millionièmes (1,08 → 1 080 000).
const rateScale = 1000000;

/// Convertit des centimes avec un taux en millionièmes, arrondi au centime
/// le plus proche (demi-centime vers le haut).
int convertCents(int cents, int rateMicros) =>
    roundHalfUp(cents * rateMicros, rateScale);

/// Lit un montant saisi (`12,5`, `12.50`, `1 234,56`) en centimes.
/// Renvoie null si le texte n'est pas un montant.
int? parseCents(String input) {
  var t = input.trim().replaceAll(RegExp(r'[\s  €$£]'), '');
  if (t.isEmpty) return null;
  var neg = false;
  if (t.startsWith('-') || t.startsWith('−')) {
    neg = true;
    t = t.substring(1);
  }
  // Le dernier séparateur suivi de 1 ou 2 chiffres est la virgule décimale.
  final m = RegExp(r'^([0-9.,]*?)(?:[.,]([0-9]{1,2}))?$').firstMatch(t);
  if (m == null) return null;
  final intPart = (m.group(1) ?? '').replaceAll(RegExp(r'[.,]'), '');
  final frac = (m.group(2) ?? '').padRight(2, '0');
  if (intPart.isEmpty && (m.group(2) ?? '').isEmpty) return null;
  // Au-delà de 13 chiffres (mille milliards), ce n'est pas un vrai montant :
  // on refuse au lieu de planter ou de déborder.
  if (intPart.length > 13) return null;
  final v = int.parse(intPart.isEmpty ? '0' : intPart) * 100 + int.parse(frac);
  return neg ? -v : v;
}

/// Centimes → texte d'édition (`1250` → `12,50`).
String centsToInput(int cents) {
  final neg = cents < 0;
  final a = cents.abs();
  final s = '${a ~/ 100},${(a % 100).toString().padLeft(2, '0')}';
  return neg ? '-$s' : s;
}
