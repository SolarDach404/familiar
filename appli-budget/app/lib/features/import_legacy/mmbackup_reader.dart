// Lecteur des sauvegardes .mmbackup de l'ancienne appli.
// Port Dart fidèle de reference/mmbackup_reader.py (la spécification
// exécutable) : mêmes règles, mêmes résultats (vérifié par les tests).
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:sqlite3/common.dart';

const knownDbVersion = 35;
const _zipMagic = [0x50, 0x4B, 0x03, 0x04];

/// Noms proposés quand `category.title` est vide (catégorie d'origine).
const defaultCategoryNames = <String, String>{
  'Expense/heart': 'Santé',
  'Expense/purse': 'Achats',
  'Expense/home': 'Logement',
  'Expense/cafe': 'Café & restaurant',
  'Expense/education': 'Éducation',
  'Expense/present': 'Cadeaux',
  'Expense/products': 'Courses',
  'Expense/family': 'Famille',
  'Expense/sport': 'Sport',
  'Expense/transport': 'Transport',
  'Expense/other': 'Autre',
  'Income/prepaid': 'Salaire',
  'Income/present': 'Cadeaux reçus',
  'Income/bank': 'Intérêts',
  'Income/other': 'Autre',
};

class BackupFormatException implements Exception {
  BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LegacyAccount {
  LegacyAccount(this.row);
  final Map<String, Object?> row;
  String get uid => row['uid'] as String;
  String get title => (row['title'] as String?) ?? '';
  String get icon => (row['icon'] as String?) ?? 'wallet';
  int get color => (row['color'] as int?) ?? 0xFFE9C98B;
  String get currency => (row['currencyCode'] as String?) ?? 'EUR';
  String get comment => (row['comment'] as String?) ?? '';
  bool get ignoreInBalance => (row['ignoreInBalance'] as int? ?? 0) == 1;
  bool get archived => (row['isArchived'] as int? ?? 0) == 1;
  bool get favorite => (row['isFavorite'] as int? ?? 0) == 1;
  int get position => (row['position'] as int?) ?? 0;
}

class LegacyCategory {
  LegacyCategory(this.row);
  final Map<String, Object?> row;
  String get uid => row['uid'] as String;
  String get title => (row['title'] as String?) ?? '';
  String get type => row['type'] as String;
  String get icon => (row['icon'] as String?) ?? 'other';
  int get color => (row['color'] as int?) ?? 0xFFE9C98B;
  int get limitAmount => (row['limitAmount'] as int?) ?? 0;
  int get position => (row['position'] as int?) ?? 0;
  bool get archived => (row['isArchived'] as int? ?? 0) == 1;
  bool get isDefault => title.trim().isEmpty;
  String get displayTitle =>
      isDefault ? (defaultCategoryNames['$type/$icon'] ?? icon) : title;
}

class LegacyTransaction {
  LegacyTransaction(this.row, this.accountUid, this.categoryUid);
  final Map<String, Object?> row;
  final String? accountUid;
  final String? categoryUid;
  String get uid => row['uid'] as String;
  String get type => row['type'] as String;
  int get amount => (row['amountInAccountCurrency'] as int?) ?? 0;
  String? get accountCurrency => row['accountCurrencyCode'] as String?;
  int? get realAmount => row['amountInRealCurrency'] as int?;
  String? get realCurrency => row['realCurrencyCode'] as String?;
  String get date => row['date'] as String;
  String get comment => (row['comment'] as String?) ?? '';
  String? get created => row['created'] as String?;
  String? get modified => row['modified'] as String?;
}

class LegacyTransfer {
  LegacyTransfer(this.row, this.fromAccountUid, this.toAccountUid);
  final Map<String, Object?> row;
  final String? fromAccountUid;
  final String? toAccountUid;
  String get uid => row['uid'] as String;
  int get fromAmount => (row['fromAmount'] as int?) ?? 0;
  String get fromCurrency => (row['fromCurrencyCode'] as String?) ?? 'EUR';

  /// NULL dans la sauvegarde quand même devise : = fromAmount.
  int get toAmount => (row['toAmount'] as int?) ?? fromAmount;
  String get toCurrency => (row['toCurrencyCode'] as String?) ?? fromCurrency;
  String get date => row['date'] as String;
  String get comment => (row['comment'] as String?) ?? '';
}

class LegacyReminder {
  LegacyReminder(this.row);
  final Map<String, Object?> row;
  String get uid => row['uid'] as String;
  String? get period => row['period'] as String?;
  String? get time => row['time'] as String?;
  String? get remindingType => row['remindingType'] as String?;
  bool get enabled => (row['enabled'] as int? ?? 0) == 1;
}

class BalanceCheck {
  BalanceCheck(this.accountUid, this.title, this.computed, this.stored);
  final String accountUid;
  final String title;
  final int computed;
  final int? stored;
  bool get ok => stored == null || stored == computed;
}

class LegacyBackup {
  LegacyBackup({
    required this.dbUserVersion,
    required this.meta,
    required this.defaultCurrency,
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.transfers,
    required this.reminders,
    required this.rates,
    required this.balanceCheck,
    required this.warnings,
  });

  final int dbUserVersion;
  final Map<String, Object?> meta;
  final String defaultCurrency;
  final List<LegacyAccount> accounts;
  final List<LegacyCategory> categories;
  final List<LegacyTransaction> transactions;
  final List<LegacyTransfer> transfers;
  final List<LegacyReminder> reminders;
  final List<Map<String, Object?>> rates;
  final List<BalanceCheck> balanceCheck;
  final List<String> warnings;

  bool get balancesOk => balanceCheck.every((b) => b.ok);
  int get uncategorizedCount =>
      transactions.where((t) => t.categoryUid == null).length;
}

/// Ouvre la base SQLite extraite (en lecture seule) : fourni par la plateforme.
/// Renvoie la base et une fonction de nettoyage (fichier temporaire).
typedef DbOpener = (CommonDatabase, void Function()) Function(Uint8List dbBytes);

/// Extrait `MyFinance.db` et `backup_meta` de l'enveloppe.
(Uint8List db, Map<String, Object?> meta) extractBackup(Uint8List raw) {
  final start = _indexOf(raw, _zipMagic);
  if (start < 0) {
    throw BackupFormatException(
        "Signature ZIP introuvable : ce n'est pas un .mmbackup connu.");
  }
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(Uint8List.sublistView(raw, start));
  } catch (e) {
    throw BackupFormatException('Archive ZIP illisible : $e');
  }
  final dbFile = zip.findFile('MyFinance.db');
  if (dbFile == null) {
    if (zip.findFile('manifest.json') != null) {
      throw BackupFormatException('Ce fichier est une sauvegarde de Budget : '
          'ouvre Plus, puis Sauvegardes, puis « Restaurer une sauvegarde ».');
    }
    throw BackupFormatException('MyFinance.db absent de l\'archive '
        '(contenu : ${zip.files.map((f) => f.name).toList()..sort()}).');
  }
  var meta = <String, Object?>{};
  final metaFile = zip.findFile('backup_meta');
  if (metaFile != null) {
    try {
      final m = jsonDecode(utf8.decode(metaFile.content));
      if (m is Map<String, Object?>) meta = m;
    } catch (_) {}
  }
  final bytes = dbFile.readBytes();
  if (bytes == null) throw BackupFormatException('MyFinance.db illisible.');
  return (bytes, meta);
}

/// Lit une sauvegarde complète. Lève [BackupFormatException] si invalide.
LegacyBackup readBackup(Uint8List raw, DbOpener open) {
  final (dbBytes, meta) = extractBackup(raw);
  final CommonDatabase con;
  final void Function() cleanup;
  try {
    (con, cleanup) = open(dbBytes);
  } catch (e) {
    throw BackupFormatException('Base illisible : $e');
  }
  try {
    return _readDb(con, meta);
  } on SqliteException catch (e) {
    throw BackupFormatException('Base corrompue ou inattendue : ${e.message}');
  } finally {
    con.close();
    cleanup();
  }
}

List<Map<String, Object?>> _rows(CommonDatabase con, String sql) => [
      for (final r in con.select(sql)) Map<String, Object?>.from(r),
    ];

LegacyBackup _readDb(CommonDatabase con, Map<String, Object?> meta) {
  final userVersion = con.select('PRAGMA user_version').first.values.first as int;
  final warnings = <String>[];
  if (userVersion != knownDbVersion) {
    warnings.add(
        'Version de base $userVersion ≠ $knownDbVersion : vérifier le mapping.');
  }

  // Liens actifs, le plus récent gagne.
  final links = <String, String>{};
  for (final l in _rows(
      con,
      'SELECT entityType, entityUid, otherType, otherUid, modified FROM sync_link '
      'WHERE COALESCE(isRemoved,0)=0 ORDER BY modified')) {
    links['${l['entityUid']}|${l['otherType']}'] = l['otherUid'] as String;
  }

  final settings = {
    for (final r in _rows(con,
        'SELECT uid, value FROM syncable_settings WHERE COALESCE(isRemoved,0)=0'))
      r['uid'] as String: r['value'],
  };
  final defaultCurrency = (settings['defaultCurrencyCode'] as String?) ?? 'EUR';

  final accounts = _rows(
          con,
          'SELECT uid, title, icon, color, currencyCode, comment, ignoreInBalance, '
          'isActive, isArchived, isFavorite, position, created, modified '
          'FROM account WHERE COALESCE(isRemoved,0)=0 ORDER BY position')
      .map(LegacyAccount.new)
      .toList();
  final stored = {
    for (final r in _rows(con, 'SELECT uid, value FROM account_balance'))
      r['uid'] as String: r['value'] as int?,
  };

  final categories = _rows(
          con,
          'SELECT uid, title, type, icon, color, limitAmount, position, isArchived, '
          'useCount, created, modified FROM category WHERE COALESCE(isRemoved,0)=0 '
          'ORDER BY type, position')
      .map(LegacyCategory.new)
      .toList();

  final transactions = <LegacyTransaction>[];
  for (final t in _rows(
      con,
      'SELECT uid, type, amountInAccountCurrency, accountCurrencyCode, '
      'amountInRealCurrency, realCurrencyCode, amountInDefaultCurrency, date, '
      'comment, created, modified FROM `transaction` '
      'WHERE COALESCE(isRemoved,0)=0 ORDER BY date, created')) {
    final uid = t['uid'] as String;
    final tx = LegacyTransaction(
        t, links['$uid|Account'], links['$uid|Category']);
    if (tx.type != 'Expense' && tx.type != 'Income') {
      warnings.add("Type d'opération inconnu '${tx.type}' ($uid).");
    }
    if (tx.accountUid == null) warnings.add('Opération sans compte : $uid.');
    transactions.add(tx);
  }

  final transfers = [
    for (final r in _rows(
        con,
        'SELECT uid, fromAmount, fromCurrencyCode, toAmount, toCurrencyCode, date, '
        'comment, created, modified FROM transfer WHERE COALESCE(isRemoved,0)=0 '
        'ORDER BY date, created'))
      LegacyTransfer(r, links['${r['uid']}|FromAccount'],
          links['${r['uid']}|ToAccount']),
  ];

  final reminders = _rows(
          con,
          'SELECT uid, title, text, period, customPeriodData, transactionType, startDate, '
          'endDate, time, amount, enabled, addAutomatically, remindingType, standardUid '
          'FROM reminding WHERE COALESCE(isRemoved,0)=0')
      .map(LegacyReminder.new)
      .toList();
  final rates = _rows(
      con, 'SELECT fromCurrencyCode, toCurrencyCode, value, modified FROM rates');

  // Contrôle des soldes.
  final computed = {for (final a in accounts) a.uid: 0};
  for (final t in transactions) {
    if (computed.containsKey(t.accountUid)) {
      final sign = t.type == 'Income' ? 1 : -1;
      computed[t.accountUid!] = computed[t.accountUid!]! + sign * t.amount;
    }
  }
  for (final tr in transfers) {
    if (computed.containsKey(tr.fromAccountUid)) {
      computed[tr.fromAccountUid!] = computed[tr.fromAccountUid!]! - tr.fromAmount;
    }
    if (computed.containsKey(tr.toAccountUid)) {
      computed[tr.toAccountUid!] = computed[tr.toAccountUid!]! + tr.toAmount;
    }
  }
  final check = [
    for (final a in accounts)
      BalanceCheck(a.uid, a.title, computed[a.uid]!, stored[a.uid]),
  ];

  return LegacyBackup(
    dbUserVersion: userVersion,
    meta: meta,
    defaultCurrency: defaultCurrency,
    accounts: accounts,
    categories: categories,
    transactions: transactions,
    transfers: transfers,
    reminders: reminders,
    rates: rates,
    balanceCheck: check,
    warnings: warnings,
  );
}

int _indexOf(Uint8List data, List<int> pattern) {
  outer:
  for (var i = 0; i <= data.length - pattern.length; i++) {
    for (var j = 0; j < pattern.length; j++) {
      if (data[i + j] != pattern[j]) continue outer;
    }
    return i;
  }
  return -1;
}
