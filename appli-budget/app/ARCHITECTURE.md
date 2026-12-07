# Architecture

## Dossiers
```
lib/
  main.dart            ouverture de la base chiffrée, réglages, tâches de démarrage (récurrences, notifications, sauvegarde auto)
  app.dart             MaterialApp, routes go_router, squelette à 4 onglets
  core/                money.dart (centimes, Rate ×10^8), calc.dart (calculatrice), dates.dart (périodes, mois personnalisé), kv_store.dart
  data/                tables.dart (drift), database.dart (migrations), repository.dart, category_repository.dart,
                       planning.dart (récurrences, prévision, budgets), providers.dart (Riverpod), connection/ (natif chiffré / web démo)
  features/<fonction>/ écrans + logique propre à la fonction (import_legacy, import_csv, backup, reports, security, …)
  theme/               10 palettes Familiar, jetons, ThemeExtension, code FD-, contraste, fonds, contrôleur
  l10n/                ARB (fr par défaut, en)
tool/                  install_toolchain.sh, privacy_check.sh, mmbackup_reader.py, make_fake_mmbackup.py, fetch_web_sqlite.sh
test/                  core, data, import_legacy, import_csv, backup, reports, theme, drift (migrations), widget (fumée)
drift_schemas/         schémas exportés (v1, v2) pour les tests de migration
```

## Base de données (drift, SQLite chiffré sqlite3mc)
| Table | Contenu |
|---|---|
| `accounts` | nom, icône, couleur, devise, inclus dans le total, archivé, favori, position, `legacy_uid` |
| `categories` | nom, type (dépense/revenu), icône, couleur, `parent_id` (1 niveau), archivé, position, nb d'usages, `legacy_uid` |
| `transactions` | type, compte, catégorie, montant (centimes, devise du compte), montant/devise d'origine, jour `AAAA-MM-JJ`, note, statut (payée/prévue), règle récurrente, `legacy_uid` |
| `transfers` | compte source/destination, montants et devises des deux côtés, jour, note, `legacy_uid` |
| `recurring_rules` | type, compte, catégorie, montant, fréquence × intervalle, début/fin, heure, mode (auto/rappel), dernier jour traité |
| `budgets` | budget mensuel par catégorie |
| `rates` | taux (de, vers) ×10^8, date, source (manuel/BCE) |
| `settings` | clé → valeur (réglages, thème, PIN haché) |

- Soldes = somme SQL des opérations payées ± virements (pas de solde stocké, donc pas d'incohérence).
- `legacy_uid` : identifiant de l'ancienne appli → réimport sans doublon.
- Migrations : `stepByStep` (v1 → v2 ajoute les index par jour), testées par `test/drift/`.

## Flux importants
- **Import .mmbackup** : `readMmBackup` (cherche `PK\x03\x04`, dézippe en mémoire, écrit `MyFinance.db` dans un dossier temporaire, ouvre en lecture seule, supprime toujours le dossier) → aperçu → `importMmBackup` (une transaction, blocage si écart de solde sauf forçage).
- **Sauvegarde .budgetbackup** : ZIP `manifest.json` (+ SHA-256) et `data.json` (ou `data.json.enc` AES-256-GCM, PBKDF2 600k). Restauration = lecture + vérification + aperçu, sauvegarde de sécurité, remplacement en une transaction.
- **Thème** : `themeControllerProvider` (persisté dans `settings`) → `familiarThemeDataProvider` → `MaterialApp.theme` ; `FamiliarBackground` dessine fond + voile + 3 lueurs. Thèmes Briefing (`lib/theme/briefing.dart`) : palette avec un champ `briefing` (accent + style) ; `GlassCard` applique alors la recette des cartes Briefing.
- **Verrouillage** : `LockGate` enveloppe toute l'appli ; PIN haché PBKDF2 ; `FLAG_SECURE` via le canal `budget/secure` (MainActivity).

## Dépendances (toutes locales, aucune ne contacte Internet sauf `http` dans la version online)
drift + sqlite3 (sqlite3mc), flutter_riverpod, go_router, fl_chart, flutter_secure_storage, local_auth, flutter_local_notifications + timezone + flutter_timezone, file_picker, archive, cryptography, crypto, csv, http, intl, path_provider, material_ui, cupertino_ui. Liste complète : sortie de `tool/privacy_check.sh`.
