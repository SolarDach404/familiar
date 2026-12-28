import 'dart:convert';

import '../../core/money.dart';

/// Texte d'un fichier : UTF-8, sinon Windows-1252, l'encodage des CSV d'Excel
/// et de beaucoup de banques françaises.
String decodeCsv(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    const special = {0x80: '€', 0x85: '…', 0x8C: 'Œ', 0x91: '‘', 0x92: '’', 0x93: '“', 0x94: '”', 0x96: '–', 0x97: '—', 0x9C: 'œ'};
    return bytes.map((b) => special[b] ?? String.fromCharCode(b)).join();
  }
}

/// Lecture CSV simple (guillemets, séparateur détecté).
List<List<String>> parseCsv(String text, {String? separator}) {
  final t = text.startsWith('﻿') ? text.substring(1) : text;
  final sep = separator ?? detectSeparator(t);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < t.length; i++) {
    final ch = t[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < t.length && t[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == sep) {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < t.length && t[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
  }
  return rows;
}

String detectSeparator(String text) {
  final first = text.split(RegExp(r'\r?\n')).first;
  final counts = {for (final s in [';', ',', '\t']) s: s.allMatches(first).length};
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

enum DateFormatGuess { ymd, dmy, mdy }

extension DateFormatGuessLabel on DateFormatGuess {
  String get label => switch (this) {
        DateFormatGuess.ymd => 'AAAA-MM-JJ',
        DateFormatGuess.dmy => 'JJ/MM/AAAA',
        DateFormatGuess.mdy => 'MM/JJ/AAAA',
      };
}

DateTime? parseDateWith(String s, DateFormatGuess f) {
  final p = s.trim().split(RegExp(r'[-/. T]')).where((x) => x.isNotEmpty).toList();
  if (p.length < 3) return null;
  final n = p.take(3).map(int.tryParse).toList();
  if (n.any((x) => x == null)) return null;
  var (y, m, d) = switch (f) {
    DateFormatGuess.ymd => (n[0]!, n[1]!, n[2]!),
    DateFormatGuess.dmy => (n[2]!, n[1]!, n[0]!),
    DateFormatGuess.mdy => (n[2]!, n[0]!, n[1]!),
  };
  if (y < 100) y += 2000;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  return dt.month == m ? dt : null;
}

/// Devine le format de date qui lit toutes les valeurs.
DateFormatGuess guessDateFormat(Iterable<String> samples) {
  for (final f in [DateFormatGuess.ymd, DateFormatGuess.dmy, DateFormatGuess.mdy]) {
    if (samples.where((s) => s.trim().isNotEmpty).every((s) => parseDateWith(s, f) != null)) return f;
  }
  return DateFormatGuess.dmy;
}

/// Virgule décimale (« 12,50 ») ou point (« 12.50 ») ?
bool guessDecimalComma(Iterable<String> samples) {
  var comma = 0, dot = 0;
  for (final s in samples) {
    if (RegExp(r',\d{1,2}$').hasMatch(s.trim())) comma++;
    if (RegExp(r'\.\d{1,2}$').hasMatch(s.trim())) dot++;
  }
  return comma >= dot;
}

/// Montant en centimes, selon le séparateur décimal choisi.
int? parseAmount(String s, {required bool decimalComma}) {
  var t = s.trim().replaceAll(RegExp(r'[\s  €$£]'), '');
  t = decimalComma ? t.replaceAll('.', '') : t.replaceAll(',', '');
  return parseCents(t.replaceAll('.', ','));
}
