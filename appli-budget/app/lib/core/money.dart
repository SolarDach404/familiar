import 'package:intl/intl.dart';

/// Code de devise à trois lettres majuscules (EUR, USD…).
bool isCurrencyCode(String s) => RegExp(r'^[A-Z]{3}$').hasMatch(s);

/// Une somme d'argent : un nombre entier de centimes + un code devise ISO 4217.
///
/// Règle du projet : jamais de `double` pour l'argent. Les conversions
/// arrondissent au centime le plus proche ; un demi-centime est arrondi
/// vers le haut (vers +∞).
class Money implements Comparable<Money> {
  const Money(this.cents, this.currency);

  const Money.zero(this.currency) : cents = 0;

  final int cents;
  final String currency;

  bool get isNegative => cents < 0;
  bool get isZero => cents == 0;

  Money operator +(Money other) {
    _check(other);
    return Money(cents + other.cents, currency);
  }

  Money operator -(Money other) {
    _check(other);
    return Money(cents - other.cents, currency);
  }

  Money operator -() => Money(-cents, currency);

  Money abs() => Money(cents.abs(), currency);

  void _check(Money other) {
    if (other.currency != currency) {
      throw ArgumentError('Devises différentes : $currency et ${other.currency}');
    }
  }

  /// Convertit avec un taux exprimé en « 1 unité de [currency] = rate unités de [to] ».
  Money convert(String to, Rate rate) {
    if (to == currency) return this;
    return Money(rate.apply(cents), to);
  }

  @override
  int compareTo(Money other) {
    _check(other);
    return cents.compareTo(other.cents);
  }

  @override
  bool operator ==(Object other) =>
      other is Money && other.cents == cents && other.currency == currency;

  @override
  int get hashCode => Object.hash(cents, currency);

  @override
  String toString() => format(this);
}

/// Taux de change stocké comme un entier : valeur × 10^8 (pas de `double`).
class Rate {
  const Rate(this.e8);

  /// Lit un taux écrit en texte (`1.08`, `1,0825`).
  factory Rate.parse(String text) {
    final t = text.trim().replaceAll(',', '.');
    final m = RegExp(r'^(\d+)(?:\.(\d{0,8})\d*)?$').firstMatch(t);
    if (m == null) throw FormatException('Taux invalide : $text');
    final whole = int.parse(m.group(1)!);
    final frac = (m.group(2) ?? '').padRight(8, '0');
    return Rate(whole * 100000000 + int.parse(frac));
  }

  static const one = Rate(100000000);

  final int e8;

  /// Applique le taux à un montant en centimes, arrondi demi-centime vers le haut.
  int apply(int cents) => roundDiv(BigInt.from(cents) * BigInt.from(e8), BigInt.from(100000000));

  Rate inverse() => Rate(roundDiv(BigInt.from(100000000) * BigInt.from(100000000), BigInt.from(e8)));

  @override
  String toString() {
    final whole = e8 ~/ 100000000;
    var frac = (e8 % 100000000).toString().padLeft(8, '0');
    frac = frac.replaceFirst(RegExp(r'0+$'), '');
    return frac.isEmpty ? '$whole' : '$whole.$frac';
  }

  @override
  bool operator ==(Object other) => other is Rate && other.e8 == e8;

  @override
  int get hashCode => e8.hashCode;
}

/// Division entière arrondie au plus proche, la moitié vers +∞.
int roundDiv(BigInt num, BigInt den) {
  if (den.isNegative) {
    num = -num;
    den = -den;
  }
  // floor((2*num + den) / (2*den))
  final n = num * BigInt.two + den;
  final d = den * BigInt.two;
  var q = n ~/ d;
  if (n.isNegative && q * d != n) q -= BigInt.one; // ~/ tronque vers 0 : on veut floor
  return q.toInt();
}

const _symbols = {'EUR': '€', 'USD': r'$', 'GBP': '£', 'CHF': 'CHF', 'JPY': '¥'};

/// Nombre de décimales de la devise (0 pour le yen, 2 sinon).
int currencyDecimals(String code) => const {'JPY': 0, 'KRW': 0}[code] ?? 2;

/// Formate `1234.5 €` à la française : `1 234,50 €`.
String format(Money m, {bool signed = false, bool symbol = true}) {
  final f = NumberFormat.currency(
    locale: 'fr_FR',
    symbol: symbol ? (_symbols[m.currency] ?? m.currency) : '',
    decimalDigits: 2,
  );
  final text = f.format(m.cents.abs() / 100).trim();
  final sign = m.cents < 0 ? '−' : (signed && m.cents > 0 ? '+' : '');
  return '$sign$text';
}

/// Lit un montant saisi (`12,5`, `12.50`, `1 234,56`) en centimes. Pas de `double`.
int parseCents(String text) {
  var t = text.trim().replaceAll(RegExp(r'[\s  €$£]'), '');
  var negative = false;
  if (t.startsWith('-') || t.startsWith('−')) {
    negative = true;
    t = t.substring(1);
  }
  // Le dernier séparateur suivi de 1 ou 2 chiffres est le séparateur décimal.
  final m = RegExp(r'^(.*?)(?:[.,](\d{1,2}))?$').firstMatch(t)!;
  final intPart = m.group(1)!.replaceAll(RegExp(r'[.,]'), '');
  final frac = (m.group(2) ?? '').padRight(2, '0');
  if (intPart.isEmpty && frac == '00') throw FormatException('Montant invalide : $text');
  if (!RegExp(r'^\d*$').hasMatch(intPart)) throw FormatException('Montant invalide : $text');
  final cents = (intPart.isEmpty ? 0 : int.parse(intPart)) * 100 + int.parse(frac);
  return negative ? -cents : cents;
}
