import 'money.dart';

/// Calcule une expression du clavier intégré (`12,50+3×2`) en centimes.
///
/// Opérateurs : `+ − × ÷` (et `- * /`). `×` et `÷` passent avant `+` et `−`.
/// Tout le calcul se fait en entiers (centimes) avec l'arrondi du projet.
int evalCents(String expr) {
  final tokens = <String>[];
  final buf = StringBuffer();
  for (final ch in expr.replaceAll(' ', '').split('')) {
    if ('+−-×*÷/'.contains(ch)) {
      if (buf.isEmpty) {
        if (tokens.isEmpty && (ch == '-' || ch == '−')) {
          buf.write('-');
          continue;
        }
        throw FormatException('Expression invalide : $expr');
      }
      tokens.add(buf.toString());
      buf.clear();
      tokens.add(_norm(ch));
    } else {
      buf.write(ch);
    }
  }
  if (buf.isEmpty) {
    if (tokens.isEmpty) return 0;
    tokens.removeLast(); // opérateur final ignoré (« 12+ » = 12)
  } else {
    tokens.add(buf.toString());
  }

  // 1er passage : × et ÷
  final terms = <Object>[parseCents(tokens.first)];
  for (var i = 1; i < tokens.length; i += 2) {
    final op = tokens[i];
    final v = parseCents(tokens[i + 1]);
    if (op == '*' || op == '/') {
      final a = terms.removeLast() as int;
      terms.add(op == '*'
          ? roundDiv(BigInt.from(a) * BigInt.from(v), BigInt.from(100))
          : (v == 0
              ? throw const FormatException('Division par zéro')
              : roundDiv(BigInt.from(a) * BigInt.from(100), BigInt.from(v))));
    } else {
      terms
        ..add(op)
        ..add(v);
    }
  }
  // 2e passage : + et −
  var total = terms.first as int;
  for (var i = 1; i < terms.length; i += 2) {
    total = terms[i] == '+' ? total + (terms[i + 1] as int) : total - (terms[i + 1] as int);
  }
  return total;
}

String _norm(String op) => switch (op) {
      '−' || '-' => '-',
      '×' || '*' => '*',
      '÷' || '/' => '/',
      _ => '+',
    };
