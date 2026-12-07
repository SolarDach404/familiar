import 'package:drift/drift.dart';

import 'db.dart';

/// Modèles de catégories proposés au premier lancement.
/// (nom, icône, couleur, sous-catégories)
const _expense = <(String, String, int, List<(String, String)>)>[
  ('Courses', 'products', 0xFF7CE0B0, [('Supermarché', 'cart'), ('Marché', 'plant')]),
  ('Logement', 'home', 0xFF7FB8FF, [('Loyer', 'key'), ('Énergie', 'bolt'), ('Internet & téléphone', 'wifi')]),
  ('Transport', 'transport', 0xFF5CE1E6, [('Carburant', 'fuel'), ('Transports en commun', 'tram')]),
  ('Café & restaurant', 'cafe', 0xFFFFA05A, []),
  ('Santé', 'heart', 0xFFFF7A93, [('Pharmacie', 'pharmacy'), ('Médecin', 'doctor')]),
  ('Loisirs', 'game', 0xFFD3A6FF, [('Abonnements', 'subscription'), ('Sorties', 'party')]),
  ('Achats', 'purse', 0xFFFF5FD2, [('Vêtements', 'clothes'), ('High-tech', 'electronics')]),
  ('Cadeaux', 'present', 0xFFFFD36B, []),
  ('Éducation', 'education', 0xFF9D7CFF, []),
  ('Famille', 'family', 0xFFB4F06E, []),
  ('Sport', 'sport', 0xFF4FE3D0, []),
  ('Factures & impôts', 'bill', 0xFFB8C6DE, []),
  ('Autre', 'other', 0xFF8E95AB, []),
];

const _income = <(String, String, int, List<(String, String)>)>[
  ('Salaire', 'prepaid', 0xFF7CE0B0, []),
  ('Cadeaux reçus', 'present', 0xFFFFD36B, []),
  ('Intérêts', 'bank', 0xFF7FB8FF, []),
  ('Remboursements', 'return', 0xFF5CE1E6, []),
  ('Autre', 'other', 0xFF8E95AB, []),
];

/// Insère les modèles si aucune catégorie n'existe. Renvoie le nombre créé.
Future<int> seedTemplates(AppDatabase db) => db.transaction(() async {
      final existing = await db.select(db.categories).get();
      if (existing.isNotEmpty) return 0;
      var pos = 0, n = 0;
      for (final (type, list) in [
        (TxType.expense, _expense),
        (TxType.income, _income),
      ]) {
        for (final (name, icon, color, kids) in list) {
          final id = await db.into(db.categories).insert(
              CategoriesCompanion.insert(
                  name: name,
                  type: type,
                  icon: Value(icon),
                  color: Value(color),
                  position: Value(pos++)));
          n++;
          for (final (kName, kIcon) in kids) {
            await db.into(db.categories).insert(CategoriesCompanion.insert(
                name: kName,
                type: type,
                icon: Value(kIcon),
                color: Value(color),
                parentId: Value(id),
                position: Value(pos++)));
            n++;
          }
        }
      }
      return n;
    });

/// Compte par défaut si aucun n'existe.
Future<void> seedDefaultAccount(AppDatabase db, String currency) async {
  final any = await db.select(db.accounts).get();
  if (any.isNotEmpty) return;
  await db.into(db.accounts).insert(AccountsCompanion.insert(
      name: 'Compte courant',
      currency: currency,
      icon: const Value('cards'),
      color: const Value(0xFFE9C98B)));
}
