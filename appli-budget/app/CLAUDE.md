# CLAUDE.md — appli budget (Flutter, Android)

Appli Android de suivi de budget, **100 % locale et privée**. Lire `ARCHITECTURE.md` et `DECISIONS.md` avant de changer quelque chose d'important.

## Règles non négociables
- Flavor `offline` (par défaut) : **jamais** de permission INTERNET. `android/app/src/offline/AndroidManifest.xml` la retire ; `tool/privacy_check.sh` le vérifie sur l'APK.
- Flavor `online` : Internet **uniquement** pour deux usages, éteints par défaut :
  - les taux BCE (`lib/features/currencies/online_rates.dart`), qui n'envoient que des codes de devises ;
  - l'envoi vers le site « second cerveau » de l'utilisateur (`lib/features/sync/second_brain.dart`), en HTTPS, seulement après avoir collé un code de liaison. L'adresse et la clé viennent de ce code : jamais dans le dépôt (il est public).
- Aucun paquet de pub / pistage / analytics / crash-reporting (liste noire dans `tool/privacy_check.sh`).
- Base drift **chiffrée** (sqlite3mc, `hooks: user_defines` dans `pubspec.yaml`), clé aléatoire dans le Keystore (flutter_secure_storage). Ne jamais ouvrir une base en clair.
- `android:allowBackup="false"` + `data_extraction_rules.xml`. `FLAG_SECURE` par défaut (désactivable).
- Argent = **centimes entiers** (`int`) + code devise (`lib/core/money.dart`). Jamais de `double` pour un montant. Demi-centime arrondi vers le haut (`roundDiv`). Taux = `Rate` (taux × 10^8, entier).
- Aucune ressource chargée depuis Internet (polices, images : tout est dans `assets/`).
- Ne jamais copier une vraie sauvegarde `.mmbackup` dans le dépôt (seules les fausses dans `test/fixtures/`). Ne jamais lire les tables `user`, `user_profile`, `sync_*`, `in_remote_settings`, `app_notifications_*`, `android_metadata`.
- Clé de signature (`android/key.properties`, `*.jks`) : jamais dans Git.

## Commandes
```bash
export PATH=/opt/flutter/bin:$PATH          # toolchain : tool/install_toolchain.sh
flutter pub get
dart run build_runner build                 # après un changement dans lib/data/tables.dart ou database.dart
flutter gen-l10n                            # après un changement dans lib/l10n/*.arb
flutter analyze                             # doit dire « No issues found! »
flutter test                                # tout doit passer
flutter build apk --flavor offline --release
flutter build apk --flavor online --release
tool/privacy_check.sh                       # après le build offline ; doit finir par « RÉSULTAT : OK »
python3 -I tool/mmbackup_reader.py FICHIER  # lecteur de référence de l'ancien format
tool/fetch_web_sqlite.sh && flutter build web   # démo web (captures seulement)
```

## Conventions
- Material : `import 'package:material_ui/material_ui.dart';` (pas `flutter/material.dart`, déprécié). Cupertino : `package:cupertino_ui`.
- État : Riverpod 3 (`Notifier`, `StreamProvider`, `.family`). Navigation : go_router (`lib/app.dart`).
- Un dossier par fonction dans `lib/features/<fonction>/` ; logique testable dans des fonctions/classes sans widget.
- Textes en français simple, tutoiement. Accessibilité : `semanticLabel`/`tooltip` sur les icônes seules, contraste AA (test `test/theme/contrast_test.dart`).
- Couleurs : toujours via `Theme.of(context)` / `context.familiar` (jamais de couleur en dur) pour que tous les thèmes marchent (7 Briefing × 5 styles, 9 Familiar, Perso).
- Tests d'abord pour la logique (argent, import, sauvegardes, planning).

## Comment faire…
- **Ajouter une colonne/table** : modifier `lib/data/tables.dart`, monter `schemaVersion` dans `database.dart`, ajouter l'étape `fromNToN+1` dans `stepByStep`, puis `dart run drift_dev make-migrations` (exporte le schéma dans `drift_schemas/`, génère `test/drift/`), puis `dart run build_runner build`. Penser à `lib/features/backup/budget_backup.dart` (`backupTables`, `_specs`).
- **Ajouter un écran** : widget dans `lib/features/<x>/`, route dans `lib/app.dart`, lien dans `lib/features/settings/settings_screen.dart`, ajouter la route au test `test/widget/app_smoke_test.dart`.
- **Ajouter un réglage** : clé dans `AppSettings._keys` (`lib/data/providers.dart`) ; lecture `ref.watch(appSettingsProvider)['clé']`, écriture `ref.read(appSettingsProvider.notifier).set('clé', 'valeur')`.
- **Ajouter un thème** : `lib/theme/themes/<nom>.dart` + `themes.dart` ; le test de contraste doit passer. Accent ou style Briefing : `lib/theme/briefing.dart` (test `test/theme/briefing_test.dart`).
- **Ajouter une icône de catégorie** : `lib/features/categories/icon_catalog.dart`. Correspondance avec l'ancienne appli : `lib/features/import_legacy/legacy_icons.dart`.
- **Ajouter une dépendance** : vérifier sur pub.dev qu'elle n'embarque ni réseau ni pistage, puis relancer `tool/privacy_check.sh`.
