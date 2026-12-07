/// Import d'opérations depuis un fichier CSV (relevé bancaire, autre appli…).
///
/// Étapes : [parseCsvText] (séparateur détecté) → [guessMapping] (colonnes),
/// [detectDateFormat] et [detectDecimal] (proposés à l'utilisateur, qui confirme)
/// → [buildPreview] (conversion + erreurs par ligne) → [importCsvRows].
library;

import 'package:csv/csv.dart';
import 'package:drift/drift.dart';

import '../../core/dates.dart';
import '../../data/database.dart';

// ---------------------------------------------------------------- Lecture

/// Contenu brut d'un CSV : toutes les lignes (la première est en général l'en-tête).
class CsvSheet {
  const CsvSheet(this.separator, this.rows);

  final String separator;
  final List<List<String>> rows;

  List<String> get header => rows.isEmpty ? const [] : rows.first;

  /// Nombre maximal de colonnes.
  int get columnCount => rows.fold(0, (m, r) => r.length > m ? r.length : m);
}

const List<String> csvSeparators = [';', ',', '\t'];

List<List<String>> _decode(String text, String sep) {
  final rows = Csv(fieldDelimiter: sep, autoDetect: false, skipEmptyLines: true).decode(text);
  return [
    for (final r in rows)
      if (!(r.length == 1 && '${r.first}'.trim().isEmpty)) [for (final c in r) c == null ? '' : '$c'],
  ];
}

/// Lit un texte CSV. Le séparateur (`;`, `,` ou tabulation) est détecté :
/// celui qui donne le nombre de colonnes le plus régulier sur les premières lignes.
/// [separator] force un séparateur. Gère l'indicateur UTF-8 (BOM) et la ligne `sep=;`.
CsvSheet parseCsvText(String text, {String? separator}) {
  var t = text.startsWith('﻿') ? text.substring(1) : text;
  final firstLine = RegExp(r'^sep=(.)\r?\n', caseSensitive: false).firstMatch(t);
  if (firstLine != null) {
    separator ??= firstLine.group(1);
    t = t.substring(firstLine.end);
  }
  if (separator != null) return CsvSheet(separator, _decode(t, separator));

  CsvSheet? best;
  var bestScore = -1.0;
  for (final sep in csvSeparators) {
    final rows = _decode(t, sep);
    final sample = rows.take(20).toList();
    if (sample.isEmpty) continue;
    final counts = <int, int>{};
    for (final r in sample) {
      counts[r.length] = (counts[r.length] ?? 0) + 1;
    }
    final mode = counts.entries.reduce((a, b) => b.value > a.value || (b.value == a.value && b.key > a.key) ? b : a);
    if (mode.key < 2) continue;
    // Régularité d'abord, puis nombre de colonnes.
    final score = mode.value / sample.length * 1000 + mode.key;
    if (score > bestScore) {
      bestScore = score;
      best = CsvSheet(sep, rows);
    }
  }
  return best ?? CsvSheet(';', _decode(t, ';'));
}

// ---------------------------------------------------------------- Colonnes

enum CsvField { date, amount, type, category, account, note, ignore }

String _normalize(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().trim().split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

const Map<CsvField, List<String>> _keywords = {
  CsvField.date: ['date', 'jour', 'day', 'date operation', 'date de l operation', 'booking date', 'transaction date'],
  CsvField.amount: ['montant', 'amount', 'somme', 'valeur', 'value', 'prix', 'price', 'total', 'sum'],
  CsvField.type: ['type', 'sens', 'nature', 'kind', 'direction', 'debit credit'],
  CsvField.category: ['categorie', 'category', 'rubrique', 'sous categorie', 'subcategory', 'poste'],
  CsvField.account: ['compte', 'account', 'banque', 'bank', 'wallet', 'portefeuille'],
  CsvField.note: [
    'note', 'notes', 'libelle', 'description', 'memo', 'commentaire', 'comment', 'label', 'details', 'detail',
    'intitule', 'objet', 'payee', 'beneficiaire', 'tiers', 'remarque',
  ],
};

/// Devine le rôle de chaque colonne d'après son titre (français ou anglais).
/// Chaque rôle n'est attribué qu'une fois ; les colonnes inconnues sont `ignore`.
Map<int, CsvField> guessMapping(List<String> header) {
  final names = header.map(_normalize).toList();
  final result = {for (var i = 0; i < header.length; i++) i: CsvField.ignore};
  final used = <CsvField>{};

  // 1) Titres identiques à un mot-clé, puis 2) titres qui commencent par un mot-clé.
  for (final exact in [true, false]) {
    for (var i = 0; i < names.length; i++) {
      if (result[i] != CsvField.ignore || names[i].isEmpty) continue;
      bool hit(String k) => exact ? names[i] == k : names[i].startsWith('$k ');
      bool hitEnd(String k) => !exact && names[i].endsWith(' $k');
      // Le rôle que le titre évoque le plus (début du titre d'abord) ; s'il est
      // déjà pris (« Date de valeur » après « Date »), la colonne reste ignorée.
      final field = _keywords.entries.where((e) => e.value.any(hit)).firstOrNull?.key ??
          _keywords.entries.where((e) => e.value.any(hitEnd)).firstOrNull?.key;
      if (field != null && used.add(field)) result[i] = field;
    }
  }
  return result;
}

// ---------------------------------------------------------------- Dates

enum CsvDateFormat {
  ymd('yyyy-MM-dd'),
  dmySlash('dd/MM/yyyy'),
  mdySlash('MM/dd/yyyy'),
  dmyDot('dd.MM.yyyy'),
  dmyDash('dd-MM-yyyy');

  const CsvDateFormat(this.pattern);
  final String pattern;

  /// Convertit [text] en jour `YYYY-MM-DD`, ou `null` si le texte ne suit pas ce format.
  /// Une heure éventuelle après la date (`2024-01-05 10:30`, `…T10:30`) est ignorée.
  String? parse(String text) {
    final t = text.trim().split(RegExp(r'[ T]')).first;
    final RegExp re;
    int yi, mi, di;
    switch (this) {
      case CsvDateFormat.ymd:
        re = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$');
        (yi, mi, di) = (1, 2, 3);
      case CsvDateFormat.dmySlash:
        re = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4}|\d{2})$');
        (yi, mi, di) = (3, 2, 1);
      case CsvDateFormat.mdySlash:
        re = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4}|\d{2})$');
        (yi, mi, di) = (3, 1, 2);
      case CsvDateFormat.dmyDot:
        re = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4}|\d{2})$');
        (yi, mi, di) = (3, 2, 1);
      case CsvDateFormat.dmyDash:
        re = RegExp(r'^(\d{1,2})-(\d{1,2})-(\d{4}|\d{2})$');
        (yi, mi, di) = (3, 2, 1);
    }
    final m = re.firstMatch(t);
    if (m == null) return null;
    var y = int.parse(m.group(yi)!);
    if (m.group(yi)!.length == 2) y += y < 70 ? 2000 : 1900;
    final mo = int.parse(m.group(mi)!);
    final d = int.parse(m.group(di)!);
    if (mo < 1 || mo > 12 || d < 1) return null;
    final date = DateTime(y, mo, d);
    if (date.month != mo || date.day != d) return null; // 31/02 refusé
    return dayKey(date);
  }
}

/// Résultat de la détection du format de date.
class DateFormatGuess {
  const DateFormatGuess(this.format, this.matched, this.total);
  final CsvDateFormat format;

  /// Nombre d'exemples lus correctement avec ce format, sur [total] non vides.
  final int matched;
  final int total;

  bool get allParsed => matched == total;
}

/// Choisit le format qui lit tous les exemples (ordre de préférence :
/// `yyyy-MM-dd`, `dd/MM/yyyy` avant `MM/dd/yyyy`, `dd.MM.yyyy`, `dd-MM-yyyy`).
/// Si aucun ne lit tout, celui qui en lit le plus.
DateFormatGuess detectDateFormat(List<String> samples) {
  final s = samples.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  DateFormatGuess? best;
  for (final f in CsvDateFormat.values) {
    final n = s.where((e) => f.parse(e) != null).length;
    if (best == null || n > best.matched) best = DateFormatGuess(f, n, s.length);
  }
  return best!;
}

// ---------------------------------------------------------------- Montants

enum DecimalSep {
  comma(','),
  dot('.');

  const DecimalSep(this.char);
  final String char;
}

String _cleanNumber(String s) =>
    s.replaceAll(RegExp('[\\s   \'’€\$£]'), '').replaceAll(RegExp('[A-Za-z]'), '');

/// Détecte le séparateur décimal (vote sur les exemples non ambigus).
/// `1 234,56`, `1.234,56` → virgule ; `1,234.56`, `12.5` → point.
/// `1,234` ou `1.234` (3 chiffres après un seul séparateur) sont ambigus et ne votent pas.
/// En cas d'égalité : virgule (usage français).
DecimalSep detectDecimal(List<String> samples) {
  var comma = 0, dot = 0;
  for (final raw in samples) {
    final s = _cleanNumber(raw);
    final lastComma = s.lastIndexOf(','), lastDot = s.lastIndexOf('.');
    if (lastComma < 0 && lastDot < 0) continue;
    if (lastComma >= 0 && lastDot >= 0) {
      lastComma > lastDot ? comma++ : dot++;
      continue;
    }
    final ch = lastComma >= 0 ? ',' : '.';
    final count = ch.allMatches(s).length;
    final digitsAfter = RegExp(r'^\d*').firstMatch(s.substring(s.lastIndexOf(ch) + 1))!.group(0)!.length;
    if (count > 1) {
      // Séparateur répété = milliers : la décimale est l'autre.
      ch == ',' ? dot++ : comma++;
    } else if (digitsAfter != 3) {
      ch == ',' ? comma++ : dot++;
    }
  }
  return dot > comma ? DecimalSep.dot : DecimalSep.comma;
}

/// Lit un montant signé en centimes avec le séparateur décimal [decimal].
/// Accepte `-`, `−`, `+`, parenthèses comptables `(12,50)` et signe final `12,50-`.
/// Lève [FormatException] (message en français) si le texte n'est pas un montant.
int parseAmountCents(String text, DecimalSep decimal) {
  var s = _cleanNumber(text);
  var negative = false;
  if (s.startsWith('(') && s.endsWith(')')) {
    negative = true;
    s = s.substring(1, s.length - 1);
  }
  if (s.endsWith('-') || s.endsWith('−')) {
    negative = !negative;
    s = s.substring(0, s.length - 1);
  }
  if (s.startsWith('-') || s.startsWith('−')) {
    negative = !negative;
    s = s.substring(1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }
  final thousands = decimal == DecimalSep.comma ? '.' : ',';
  s = s.replaceAll(thousands, '');
  final parts = s.split(decimal.char);
  if (s.isEmpty || parts.length > 2 || !RegExp(r'^\d*$').hasMatch(parts[0])) {
    throw FormatException('Montant illisible : « $text »');
  }
  var frac = parts.length == 2 ? parts[1] : '';
  if (!RegExp(r'^\d*$').hasMatch(frac) || (parts[0].isEmpty && frac.isEmpty)) {
    throw FormatException('Montant illisible : « $text »');
  }
  if (frac.length > 2) {
    if (RegExp(r'^0+$').hasMatch(frac.substring(2))) {
      frac = frac.substring(0, 2);
    } else {
      throw FormatException('Montant avec plus de 2 décimales : « $text »');
    }
  }
  final cents = (parts[0].isEmpty ? 0 : int.parse(parts[0])) * 100 + int.parse(frac.padRight(2, '0'));
  return negative ? -cents : cents;
}

/// Lit une valeur de la colonne « type ». `null` si non reconnue.
TxType? parseTxType(String text) {
  final t = _normalize(text);
  const expense = {'depense', 'depenses', 'expense', 'expenses', 'debit', 'sortie', 'retrait', 'paiement', 'achat', 'd', '-'};
  const income = {'revenu', 'revenus', 'income', 'credit', 'entree', 'recette', 'depot', 'versement', 'c', '+'};
  if (expense.contains(t) || text.trim() == '-') return TxType.expense;
  if (income.contains(t) || text.trim() == '+') return TxType.income;
  return null;
}

// ---------------------------------------------------------------- Aperçu

/// Une ligne du CSV convertie (ou ses erreurs).
class ParsedRow {
  ParsedRow(this.line);

  /// Numéro de la ligne dans le fichier (1 = première ligne lue).
  final int line;
  String? day;

  /// Montant positif en centimes.
  int? cents;
  TxType? type;
  String? category;
  String? account;
  String note = '';
  final List<String> errors = [];

  bool get ok => errors.isEmpty;
}

class CsvPreview {
  const CsvPreview(this.rows);
  final List<ParsedRow> rows;

  List<ParsedRow> get valid => rows.where((r) => r.ok).toList();
  List<ParsedRow> get invalid => rows.where((r) => !r.ok).toList();
}

/// Convertit chaque ligne de données selon [mapping], [dateFormat] et [decimal]
/// (confirmés par l'utilisateur). Le type vient de la colonne « type » si elle
/// existe et est remplie, sinon du signe du montant (négatif = dépense).
/// [defaultAccount] : nom du compte quand la colonne compte est absente ou vide.
CsvPreview buildPreview(
  CsvSheet sheet,
  Map<int, CsvField> mapping,
  CsvDateFormat dateFormat,
  DecimalSep decimal, {
  String? defaultAccount,
  bool hasHeader = true,
}) {
  int? col(CsvField f) {
    for (final e in mapping.entries) {
      if (e.value == f) return e.key;
    }
    return null;
  }

  final dateCol = col(CsvField.date), amountCol = col(CsvField.amount), typeCol = col(CsvField.type);
  final catCol = col(CsvField.category), accCol = col(CsvField.account), noteCol = col(CsvField.note);

  final out = <ParsedRow>[];
  for (var i = hasHeader ? 1 : 0; i < sheet.rows.length; i++) {
    final r = sheet.rows[i];
    String cell(int? c) => c == null || c >= r.length ? '' : r[c].trim();
    final row = ParsedRow(i + 1);

    if (dateCol == null) {
      row.errors.add('Aucune colonne « Date » choisie');
    } else {
      final raw = cell(dateCol);
      row.day = dateFormat.parse(raw);
      if (row.day == null) row.errors.add(raw.isEmpty ? 'Date manquante' : 'Date illisible : « $raw » (${dateFormat.pattern})');
    }

    int? signed;
    if (amountCol == null) {
      row.errors.add('Aucune colonne « Montant » choisie');
    } else {
      final raw = cell(amountCol);
      if (raw.isEmpty) {
        row.errors.add('Montant manquant');
      } else {
        try {
          signed = parseAmountCents(raw, decimal);
          if (signed == 0) row.errors.add('Montant nul');
        } on FormatException catch (e) {
          row.errors.add(e.message);
        }
      }
    }

    final rawType = cell(typeCol);
    if (rawType.isNotEmpty) {
      row.type = parseTxType(rawType);
      if (row.type == null) row.errors.add('Type inconnu : « $rawType » (Dépense ou Revenu attendu)');
    } else if (signed != null) {
      row.type = signed < 0 ? TxType.expense : TxType.income;
    }
    if (signed != null) row.cents = signed.abs();

    final cat = cell(catCol);
    row.category = cat.isEmpty ? null : cat;
    final acc = cell(accCol);
    row.account = acc.isNotEmpty ? acc : (defaultAccount?.trim().isNotEmpty == true ? defaultAccount!.trim() : null);
    row.note = noteCol == null || noteCol >= r.length ? '' : r[noteCol].trim();
    out.add(row);
  }
  return CsvPreview(out);
}

// ---------------------------------------------------------------- Import

class CsvImportReport {
  const CsvImportReport({
    required this.imported,
    required this.skipped,
    required this.createdCategories,
    required this.createdAccounts,
  });

  /// Opérations créées.
  final int imported;

  /// Lignes ignorées car en erreur.
  final int skipped;

  /// Noms des catégories créées (`Parent › Enfant` pour une sous-catégorie).
  final List<String> createdCategories;

  /// Noms des comptes créés (devise EUR).
  final List<String> createdAccounts;
}

const String _pathSep = '›';

String _key(String s) => s.trim().toLowerCase();

/// Importe les lignes valides de [preview] en UNE transaction (statut « payée »).
/// Crée les catégories manquantes (par nom + type ; `Parent › Enfant` crée une
/// sous-catégorie) et les comptes manquants (par nom, devise EUR).
/// Lignes sans compte : [defaultAccountId].
Future<CsvImportReport> importCsvRows(
  AppDatabase db,
  CsvPreview preview, {
  required int defaultAccountId,
}) {
  return db.transaction(() async {
    final accounts = {for (final a in await db.select(db.accounts).get()) _key(a.name): a.id};
    final categories = await db.select(db.categories).get();
    // Clé : type|parentId|nom
    final catIds = <String, int>{};
    for (final c in categories) {
      catIds.putIfAbsent('${c.type.index}|${c.parentId ?? ''}|${_key(c.name)}', () => c.id);
    }
    // Pour les noms simples : toute catégorie du bon type, de préférence de premier niveau.
    final anyLevel = <String, int>{};
    for (final c in [...categories.where((c) => c.parentId == null), ...categories.where((c) => c.parentId != null)]) {
      anyLevel.putIfAbsent('${c.type.index}|${_key(c.name)}', () => c.id);
    }

    final createdCats = <String>[];
    final createdAccs = <String>[];

    Future<int> category(String name, TxType type, int? parentId) async {
      final k = '${type.index}|${parentId ?? ''}|${_key(name)}';
      final found = catIds[k];
      if (found != null) return found;
      final id = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: name.trim(), type: type, parentId: Value(parentId)),
          );
      catIds[k] = id;
      return id;
    }

    Future<int> categoryFor(String name, TxType type) async {
      final parts = name.split(_pathSep).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (parts.length >= 2) {
        final parentKnown = catIds.containsKey('${type.index}||${_key(parts[0])}');
        final parent = await category(parts[0], type, null);
        if (!parentKnown) createdCats.add(parts[0]);
        final child = parts.sublist(1).join(' ');
        final childKnown = catIds.containsKey('${type.index}|$parent|${_key(child)}');
        final id = await category(child, type, parent);
        if (!childKnown) createdCats.add('${parts[0]} $_pathSep $child');
        return id;
      }
      final simple = parts.isEmpty ? name.trim() : parts.first;
      final found = anyLevel['${type.index}|${_key(simple)}'];
      if (found != null) return found;
      final id = await category(simple, type, null);
      anyLevel['${type.index}|${_key(simple)}'] = id;
      createdCats.add(simple);
      return id;
    }

    Future<int> accountFor(String? name) async {
      if (name == null || name.trim().isEmpty) return defaultAccountId;
      final found = accounts[_key(name)];
      if (found != null) return found;
      final id = await db.into(db.accounts).insert(AccountsCompanion.insert(name: name.trim(), currency: const Value('EUR')));
      accounts[_key(name)] = id;
      createdAccs.add(name.trim());
      return id;
    }

    var imported = 0;
    for (final r in preview.valid) {
      final type = r.type!;
      final catId = r.category == null ? null : await categoryFor(r.category!, type);
      final accId = await accountFor(r.account);
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
            type: type,
            accountId: accId,
            categoryId: Value(catId),
            amount: r.cents!,
            day: r.day!,
            note: Value(r.note),
            status: const Value(TxStatus.paid),
          ));
      imported++;
    }
    return CsvImportReport(
      imported: imported,
      skipped: preview.rows.length - imported,
      createdCategories: createdCats,
      createdAccounts: createdAccs,
    );
  });
}
