import 'package:drift/drift.dart';

part 'db.g.dart';

/// Type d'opération : 0 = dépense, 1 = revenu.
enum TxType { expense, income }

/// Statut : payée (compte dans le solde) ou prévue (seulement la prévision).
enum TxStatus { paid, planned }

enum Frequency { day, week, month, year }

/// Mode d'une récurrence : création automatique ou rappel à confirmer.
enum RecurringMode { auto, remind }

@DataClassName('Account')
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('wallet'))();
  IntColumn get color => integer().withDefault(const Constant(0xFFE9C98B))();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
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
  IntColumn get color => integer().withDefault(const Constant(0xFFE9C98B))();
  IntColumn get parentId => integer().nullable().references(Categories, #id)();
  IntColumn get monthlyBudget => integer().nullable()(); // centimes
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get legacyUid => text().nullable().unique()();
  TextColumn get legacyIconKey => text().nullable()();
}

@DataClassName('Txn')
@TableIndex(name: 'tx_date', columns: {#date})
@TableIndex(name: 'tx_account', columns: {#accountId})
@TableIndex(name: 'tx_category', columns: {#categoryId})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();

  /// Montant positif, en centimes, dans la devise du compte.
  IntColumn get amount => integer()();
  IntColumn get originalAmount => integer().nullable()();
  TextColumn get originalCurrency => text().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get status =>
      intEnum<TxStatus>().withDefault(const Constant(0))();
  IntColumn get recurringId =>
      integer().nullable().references(RecurringRules, #id)();
  TextColumn get legacyUid => text().nullable().unique()();
  DateTimeColumn get created => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get modified => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('Transfer')
class Transfers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get fromAccountId => integer().references(Accounts, #id)();
  IntColumn get toAccountId => integer().references(Accounts, #id)();
  IntColumn get fromAmount => integer()();
  IntColumn get toAmount => integer()();
  TextColumn get fromCurrency => text()();
  TextColumn get toCurrency => text()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get legacyUid => text().nullable().unique()();
}

@DataClassName('RecurringRule')
class RecurringRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  IntColumn get amount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get frequency => intEnum<Frequency>()();
  IntColumn get interval => integer().withDefault(const Constant(1))();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  IntColumn get hour => integer().withDefault(const Constant(9))();
  IntColumn get minute => integer().withDefault(const Constant(0))();
  IntColumn get mode => intEnum<RecurringMode>()();

  /// Prochaine échéance à traiter.
  DateTimeColumn get nextDate => dateTime()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  TextColumn get legacyUid => text().nullable().unique()();
}

/// Taux manuels ou en ligne, en millionièmes (1,08 → 1 080 000).
@DataClassName('Rate')
class Rates extends Table {
  TextColumn get fromCurrency => text()();
  TextColumn get toCurrency => text()();
  IntColumn get rateMicros => integer()();
  DateTimeColumn get updated => dateTime()();
  BoolColumn get manual => boolean().withDefault(const Constant(true))();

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

@DriftDatabase(tables: [
  Accounts,
  Categories,
  Transactions,
  Transfers,
  RecurringRules,
  Rates,
  Settings,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        // Les futures migrations iront ici (voir CLAUDE.md, « ajouter une
        // migration ») : `dart run drift_dev make-migrations` génère
        // `stepByStep` et les tests de migration.
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // ---------- Réglages clé/valeur ----------
  Future<String?> getSetting(String key) async {
    final row = await (select(settings)..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> putSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
