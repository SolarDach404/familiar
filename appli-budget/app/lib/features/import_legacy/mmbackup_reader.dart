import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Lecteur des sauvegardes `.mmbackup` de l'ancienne appli « Gestion budget - dépenses ».
///
/// Portage fidèle de `tool/mmbackup_reader.py` (spécification exécutable).
/// - Le fichier n'est jamais modifié (copie de la base dans un dossier temporaire, ouverte en lecture seule).
/// - Les tables privées (`user`, `user_profile`, `sync_data`, …) ne sont JAMAIS lues.

const _zipMagic = [0x50, 0x4B, 0x03, 0x04];
const dbName = 'MyFinance.db';
const metaName = 'backup_meta';
const knownDbVersion = 35;

/// Tables jamais lues (données personnelles, jetons, pub).
const privateTables = {
  'sync_action', 'sync_data', 'sync_file', 'sync_persistent', 'user', 'user_profile', 'in_remote_settings', //
};

/// Noms proposés quand `category.title` est vide (catégorie d'origine). Modifiables dans l'aperçu.
const defaultCategoryNames = <(String, String), String>{
  ('Expense', 'heart'): 'Santé',
  ('Expense', 'purse'): 'Achats',
  ('Expense', 'home'): 'Logement',
  ('Expense', 'cafe'): 'Café & restaurant',
  ('Expense', 'education'): 'Éducation',
  ('Expense', 'present'): 'Cadeaux',
  ('Expense', 'products'): 'Courses',
  ('Expense', 'family'): 'Famille',
  ('Expense', 'sport'): 'Sport',
  ('Expense', 'transport'): 'Transport',
  ('Expense', 'other'): 'Autre',
  ('Income', 'prepaid'): 'Salaire',
  ('Income', 'present'): 'Cadeaux reçus',
  ('Income', 'bank'): 'Intérêts',
  ('Income', 'other'): 'Autre',
};

class BackupError implements Exception {
  BackupError(this.message);
  final String message;
  @override
  String toString() => message;
}

class LegacyAccount {
  LegacyAccount(this.row);
  final Map<String, Object?> row;
  String get uid => row['uid'] as String;
  String get title => (row['title'] as String?) ?? '';
  String get icon => (row['icon'] as String?) ?? '';
  int get color => (row['color'] as int?) ?? 0xFF607D8B;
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
  String get type => row['type'] as String;
  String get icon => (row['icon'] as String?) ?? '';
  String get title => (row['title'] as String?) ?? '';
  int get color => (row['color'] as int?) ?? 0xFF9E9E9E;
  int get limitAmount => (row['limitAmount'] as int?) ?? 0;
  int get position => (row['position'] as int?) ?? 0;
  bool get archived => (row['isArchived'] as int? ?? 0) == 1;
  int get useCount => (row['useCount'] as int?) ?? 0;
  bool get isDefault => title.trim().isEmpty;
  String get displayTitle => isDefault ? (defaultCategoryNames[(type, icon)] ?? icon) : title;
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

  /// NULL dans la sauvegarde quand les deux comptes ont la même devise → = montant envoyé.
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
  String? get remindingType => row['remindingType'] as String?;
  String? get time => row['time'] as String?;
  bool get enabled => (row['enabled'] as int? ?? 0) == 1;
}

class BalanceCheck {
  BalanceCheck(this.accountUid, this.title, this.computed, this.stored);
  final String accountUid;
  final String title;
  final int computed;
  final int? stored;
  bool get ok => stored == null || stored == computed;
  int get gap => stored == null ? 0 : computed - stored!;
}

class MmBackupData {
  MmBackupData({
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
  int get uncategorized => transactions.where((t) => t.categoryUid == null).length;
}

/// Lit une sauvegarde à partir de ses octets. [tempDir] : dossier de travail (supprimé ensuite).
Future<MmBackupData> readMmBackup(Uint8List raw, {Directory? tempDir}) async {
  final start = _indexOf(raw, _zipMagic);
  if (start < 0) throw BackupError("Signature ZIP introuvable : ce n'est pas un .mmbackup connu.");
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(Uint8List.sublistView(raw, start));
  } catch (e) {
    throw BackupError('Archive ZIP illisible : $e');
  }
  final dbFile = zip.findFile(dbName);
  if (dbFile == null) {
    throw BackupError('$dbName absent de l\'archive (contenu : ${zip.files.map((f) => f.name).toList()..sort()}).');
  }
  var meta = <String, Object?>{};
  final metaFile = zip.findFile(metaName);
  if (metaFile != null) {
    try {
      meta = (jsonDecode(utf8.decode(metaFile.content)) as Map).cast<String, Object?>();
    } catch (_) {}
  }
  final dir = await (tempDir ?? Directory.systemTemp).createTemp('mmbackup_');
  try {
    final path = p.join(dir.path, dbName);
    await File(path).writeAsBytes(dbFile.content, flush: true);
    final Database con;
    try {
      con = sqlite3.open(path, mode: OpenMode.readOnly);
    } catch (e) {
      throw BackupError('Base illisible : $e');
    }
    try {
      return _readDb(con, meta);
    } on SqliteException catch (e) {
      throw BackupError('Base corrompue ou format inconnu : ${e.message}');
    } finally {
      con.close();
    }
  } finally {
    await dir.delete(recursive: true);
  }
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

List<Map<String, Object?>> _rows(Database con, String sql) =>
    [for (final r in con.select(sql)) Map<String, Object?>.of(r)];

MmBackupData _readDb(Database con, Map<String, Object?> meta) {
  final userVersion = con.select('PRAGMA user_version').first.values.first as int;
  final warnings = <String>[];
  if (userVersion != knownDbVersion) {
    warnings.add('Version de base $userVersion ≠ $knownDbVersion : le format a peut-être changé, vérifie l\'aperçu.');
  }

  // Liens actifs ; le plus récent (modified) gagne.
  final links = <(String, String), String>{};
  for (final l in _rows(con,
      'SELECT entityType, entityUid, otherType, otherUid, modified FROM sync_link '
      'WHERE COALESCE(isRemoved,0)=0 ORDER BY modified')) {
    links[(l['entityUid'] as String, l['otherType'] as String)] = l['otherUid'] as String;
  }

  final settings = {
    for (final r in _rows(con, 'SELECT uid, value FROM syncable_settings WHERE COALESCE(isRemoved,0)=0'))
      r['uid'] as String: r['value'],
  };
  final defaultCurrency = (settings['defaultCurrencyCode'] as String?) ?? 'EUR';

  final accounts = [
    for (final r in _rows(con,
        'SELECT uid, title, icon, color, currencyCode, comment, ignoreInBalance, isActive, isArchived, '
        'isFavorite, position, created, modified FROM account WHERE COALESCE(isRemoved,0)=0 ORDER BY position'))
      LegacyAccount(r),
  ];
  final stored = {
    for (final r in _rows(con, 'SELECT uid, value FROM account_balance')) r['uid'] as String: r['value'] as int?,
  };

  final categories = [
    for (final r in _rows(con,
        'SELECT uid, title, type, icon, color, limitAmount, position, isArchived, useCount, created, modified '
        'FROM category WHERE COALESCE(isRemoved,0)=0 ORDER BY type, position'))
      LegacyCategory(r),
  ];

  final transactions = <LegacyTransaction>[];
  for (final r in _rows(con,
      'SELECT uid, type, amountInAccountCurrency, accountCurrencyCode, amountInRealCurrency, realCurrencyCode, '
      'amountInDefaultCurrency, date, comment, created, modified FROM `transaction` '
      'WHERE COALESCE(isRemoved,0)=0 ORDER BY date, created')) {
    final uid = r['uid'] as String;
    final t = LegacyTransaction(r, links[(uid, 'Account')], links[(uid, 'Category')]);
    if (t.type != 'Expense' && t.type != 'Income') warnings.add("Type d'opération inconnu '${t.type}' ($uid).");
    if (t.accountUid == null) warnings.add('Opération sans compte : $uid.');
    transactions.add(t);
  }

  final transfers = <LegacyTransfer>[];
  for (final r in _rows(con,
      'SELECT uid, fromAmount, fromCurrencyCode, toAmount, toCurrencyCode, date, comment, created, modified '
      'FROM transfer WHERE COALESCE(isRemoved,0)=0 ORDER BY date, created')) {
    final uid = r['uid'] as String;
    transfers.add(LegacyTransfer(r, links[(uid, 'FromAccount')], links[(uid, 'ToAccount')]));
  }

  final reminders = [
    for (final r in _rows(con,
        'SELECT uid, title, text, period, customPeriodData, transactionType, startDate, endDate, time, amount, '
        'enabled, addAutomatically, remindingType, standardUid FROM reminding WHERE COALESCE(isRemoved,0)=0'))
      LegacyReminder(r),
  ];
  final rates = _rows(con, 'SELECT fromCurrencyCode, toCurrencyCode, value, modified FROM rates');

  // Contrôle des soldes.
  final computed = {for (final a in accounts) a.uid: 0};
  for (final t in transactions) {
    if (computed.containsKey(t.accountUid)) {
      computed[t.accountUid!] = computed[t.accountUid!]! + (t.type == 'Income' ? 1 : -1) * t.amount;
    }
  }
  for (final tr in transfers) {
    if (computed.containsKey(tr.fromAccountUid)) {
      computed[tr.fromAccountUid!] = computed[tr.fromAccountUid!]! - tr.fromAmount;
    }
    if (computed.containsKey(tr.toAccountUid)) computed[tr.toAccountUid!] = computed[tr.toAccountUid!]! + tr.toAmount;
  }
  final check = [for (final a in accounts) BalanceCheck(a.uid, a.title, computed[a.uid]!, stored[a.uid])];

  final unknownReminders = reminders.where((r) => r.remindingType != 'reminding').length;
  if (unknownReminders > 0) {
    warnings.add('$unknownReminders paiement(s) récurrent(s) au format inconnu : non importés '
        '(envoie une sauvegarde qui en contient pour que je les ajoute).');
  }

  return MmBackupData(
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
