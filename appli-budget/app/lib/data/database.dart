import 'package:drift/drift.dart';

import 'database.steps.dart';
import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [Accounts, Categories, Transactions, Transfers, RecurringRules, Budgets, Rates, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Version du schéma. Pour ajouter une migration : voir `CLAUDE.md` (« Ajouter une migration »).
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: stepByStep(
          // v2 : index par jour sur les opérations et les virements (rapports plus rapides).
          from1To2: (m, schema) async {
            await m.create(schema.idxTxDay);
            await m.create(schema.idxTrDay);
          },
        ),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
