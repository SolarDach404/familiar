import 'package:drift/drift.dart';

/// Type d'opération / de catégorie.
enum TxType { expense, income }

/// Statut d'une opération : payée (compte dans le solde) ou prévue (seulement dans la prévision).
enum TxStatus { paid, planned }

enum Frequency { day, week, month, year }

/// Récurrence : créée automatiquement, ou rappel à confirmer.
enum RecurringMode { auto, remind }

@DataClassName('Account')
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('wallet'))();
  IntColumn get color => integer().withDefault(const Constant(0xFF607D8B))();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  BoolColumn get includeInTotal => boolean().withDefault(const Constant(true))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get legacyUid => text().nullable().unique()();
}

@DataClassName('Category')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get type => intEnum<TxType>()();
  TextColumn get icon => text().withDefault(const Constant('category'))();
  IntColumn get color => integer().withDefault(const Constant(0xFF9E9E9E))();
  IntColumn get parentId => integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  IntColumn get useCount => integer().withDefault(const Constant(0))();
  TextColumn get legacyUid => text().nullable().unique()();
  TextColumn get legacyIconKey => text().nullable()();
}

@DataClassName('Txn')
@TableIndex(name: 'idx_tx_day', columns: {#day})
class Transactions extends Table {
  @override
  String get tableName => 'transactions';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();

  /// Montant positif, en centimes, dans la devise du compte.
  IntColumn get amount => integer()();

  /// Montant et devise saisis à l'origine, si différents de la devise du compte.
  IntColumn get originalAmount => integer().nullable()();
  TextColumn get originalCurrency => text().nullable()();

  /// Jour `YYYY-MM-DD`.
  TextColumn get day => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get status => intEnum<TxStatus>().withDefault(const Constant(0))();
  IntColumn get recurringId => integer().nullable().references(RecurringRules, #id, onDelete: KeyAction.setNull)();
  TextColumn get legacyUid => text().nullable().unique()();
  DateTimeColumn get created => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get modified => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('Transfer')
@TableIndex(name: 'idx_tr_day', columns: {#day})
class Transfers extends Table {
  IntColumn get id => integer().autoIncrement()();
  @ReferenceName('outgoingTransfers')
  IntColumn get fromAccountId => integer().references(Accounts, #id)();
  @ReferenceName('incomingTransfers')
  IntColumn get toAccountId => integer().references(Accounts, #id)();
  IntColumn get fromAmount => integer()();
  IntColumn get toAmount => integer()();
  TextColumn get fromCurrency => text()();
  TextColumn get toCurrency => text()();
  TextColumn get day => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get legacyUid => text().nullable().unique()();
  DateTimeColumn get created => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('RecurringRule')
class RecurringRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  IntColumn get amount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get frequency => intEnum<Frequency>()();

  /// Tous les N jours / semaines / mois / ans (fréquence personnalisée).
  IntColumn get every => integer().withDefault(const Constant(1))();
  TextColumn get startDay => text()();
  TextColumn get endDay => text().nullable()();

  /// Heure du rappel `HH:mm`.
  TextColumn get time => text().withDefault(const Constant('09:00'))();
  IntColumn get mode => intEnum<RecurringMode>()();

  /// Dernière échéance déjà créée (opération ou rappel).
  TextColumn get lastDoneDay => text().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get legacyUid => text().nullable().unique()();
}

@DataClassName('Budget')
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().unique().references(Categories, #id, onDelete: KeyAction.cascade)();

  /// Budget mensuel en centimes (devise principale).
  IntColumn get amount => integer()();
}

@DataClassName('RateRow')
class Rates extends Table {
  TextColumn get fromCurrency => text()();
  TextColumn get toCurrency => text()();

  /// Taux × 10^8 (entier).
  IntColumn get rateE8 => integer()();
  DateTimeColumn get updated => dateTime().withDefault(currentDateAndTime)();

  /// `manual` ou `ecb`.
  TextColumn get source => text().withDefault(const Constant('manual'))();

  @override
  Set<Column> get primaryKey => {fromCurrency, toCurrency};
}

@DataClassName('Setting')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
