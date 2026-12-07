import 'money.dart';

/// Calculatrice du clavier intégré, en centimes (aucun double).
/// Accepte `+ − × ÷` (et `- * /`), la virgule ou le point décimal,
/// avec la priorité habituelle (× et ÷ avant + et −).
/// Renvoie null si l'expression est incomplète ou invalide.
int? evaluateCents(String expr) {
  final tokens = _tokenize(expr);
  if (tokens == null || tokens.isEmpty) return null;
  // Expression terminée par un opérateur : on l'ignore (saisie en cours).
  if (tokens.last is String) tokens.removeLast();
  if (tokens.isEmpty || tokens.first is String) return null;

  // 1) × et ÷
  final reduced = <Object>[tokens.first];
  for (var i = 1; i + 1 < tokens.length; i += 2) {
    final op = tokens[i] as String;
    final rhs = tokens[i + 1] as int;
    if (op == '×' || op == '÷') {
      final lhs = reduced.removeLast() as int;
      if (op == '×') {
        reduced.add(roundHalfUp(lhs * rhs, 100));
      } else {
        if (rhs == 0) return null;
        final sign = rhs < 0 ? -1 : 1;
        reduced.add(roundHalfUp(lhs * 100 * sign, rhs * sign));
      }
    } else {
      reduced
        ..add(op)
        ..add(rhs);
    }
  }
  // 2) + et −
  var acc = reduced.first as int;
  for (var i = 1; i + 1 < reduced.length; i += 2) {
    final op = reduced[i] as String;
    final v = reduced[i + 1] as int;
    acc = op == '+' ? acc + v : acc - v;
  }
  return acc;
}

/// Vrai si l'expression contient un opérateur (affiche le résultat en direct).
bool hasOperator(String expr) => RegExp(r'[+\-−×÷*/]').hasMatch(expr.length > 1
    ? expr.substring(1)
    : '');

List<Object>? _tokenize(String expr) {
  final out = <Object>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isEmpty) return;
    final v = parseCents(buf.toString());
    buf.clear();
    if (v == null) throw const FormatException();
    out.add(v);
  }

  try {
    for (final ch in expr.replaceAll(' ', '').split('')) {
      const map = {'+': '+', '-': '−', '−': '−', '*': '×', '×': '×', '/': '÷', '÷': '÷'};
      final op = map[ch];
      if (op != null) {
        if (buf.isEmpty && out.isEmpty && op == '−') {
          buf.write('-');
          continue;
        }
        flush();
        if (out.isEmpty || out.last is String) return null;
        out.add(op);
      } else if (RegExp(r'[0-9.,]').hasMatch(ch)) {
        buf.write(ch);
      } else {
        return null;
      }
    }
    flush();
  } on FormatException {
    return null;
  }
  return out;
}
