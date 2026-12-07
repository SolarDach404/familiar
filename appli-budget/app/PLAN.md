# Plan de construction — appli budget privée

Source : `appli-budget/PROMPT_FINAL.md` (+ `PROMPT_COMPLET.md`, `SPEC_IMPORT_MMBACKUP.md`).
Chaque case cochée = tests verts + `flutter analyze` propre + `tool/privacy_check.sh` vert + commit poussé.

## Étape 0 — Préparation
- [x] Lire le cahier des charges, la spec d'import, le lecteur Python, le dashboard (`style.css`, `app.js`).
- [x] Tests Python de référence verts (`python3 -I -m unittest discover -s appli-budget/reference/tests`).
- [x] Installer Flutter stable, JDK 21, SDK Android ; `flutter doctor` ; APK « hello world ».
- [x] Noter la recette d'installation (`tool/install_toolchain.sh`).

## Étape 1 — Fondations
- [x] Projet Flutter `appli-budget/app` (package `fr.familiar.perso.budget`), flavors `offline` / `online`.
- [x] `core/` : `Money` (centimes + devise, arrondi demi-centime vers le haut), dates (mois personnalisé), erreurs.
- [x] `data/` : base drift chiffrée (sqlite3mc), tables, DAO, migrations `stepByStep`, schéma exporté + test de migration.
- [x] `tool/privacy_check.sh`.

## Étape 2 — Comptes, opérations, virements
- [x] Dépôts + tests (soldes, total hors comptes exclus, virements multi-devises).

## Étape 3 — Catégories (prioritaire)
- [x] Créer, renommer, supprimer avec réaffectation, fusionner, archiver, réordonner, sous-catégories (1 niveau).
- [x] Icônes Material (~100, par thème, avec recherche), couleurs, budget mensuel.
- [x] Création à la volée depuis l'ajout rapide.
- [x] Modèles au premier lancement (sauf import d'abord).
- [x] Tests : création, renommage, suppression+réaffectation, fusion, sous-catégorie, totaux incluant sous-catégories.

## Étape 4 — Import `.mmbackup` (prioritaire)
- [x] Lecteur Dart (en-tête, ZIP, SQLite lecture seule, liens `sync_link`, tables privées jamais lues).
- [x] Contrôle d'intégrité des soldes, blocage + forçage.
- [x] Aperçu (compteurs, noms modifiables, soldes, avertissements), import en une transaction, réimport sans doublon.
- [x] Tests : mêmes résultats que le lecteur Python sur la fausse sauvegarde, « pas un ZIP », « base corrompue ».
- [x] `tool/mmbackup_reader.py`, `tool/make_fake_mmbackup.py`.

## Étape 5 — Thèmes Familiar (prioritaire)
- [x] 9 thèmes à l'identique + Perso, tokens par thème, `ThemeExtension` (verre, lueurs).
- [x] Fond animé (3 lueurs), coupé si « réduire les animations » ou mode économie.
- [x] Fonds d'écran intégrés + import (8 max) + voile.
- [x] Éditeur « Style » : 8 couleurs, Surprise me, code `FD-` compatible, couleurs du fond, thème selon l'heure, thème suivant.
- [x] Galerie du thème. Test de contraste WCAG AA.

## Étape 6 — Accueil et graphiques
- [x] Solde, anneau par catégorie, sélecteur de période glissable (mois futurs compris).

## Étape 7 — Rapports et recherche
- [x] Périodes, par catégorie/compte, tri, courbe du solde, comparaison période précédente.
- [x] Recherche et filtres.

## Étape 8 — Récurrences, prévues, prévision
- [x] Règles récurrentes (auto / rappel), opérations prévues + « marquer payée », prévision à une date.

## Étape 9 — Budgets
- [x] Progression, alertes 80 % / 100 %.

## Étape 10 — Verrouillage
- [x] PIN + empreinte, délai réglable, `FLAG_SECURE` désactivable.

## Étape 11 — Sauvegardes et export
- [x] `.budgetbackup` (ZIP data.json + manifest.json SHA-256), mot de passe AES-256-GCM + PBKDF2/Argon2id.
- [x] Sauvegarde auto, rotation, restauration avec aperçu + sauvegarde préalable. Test aller-retour.
- [x] Export CSV / Excel. Import CSV générique (import Excel direct : non, voir DECISIONS 10).

## Étape 12 — Version `online`
- [x] Taux BCE (Frankfurter), désactivés par défaut, flavor `online` seule avec `INTERNET`.

## Étape 13 — Livraison
- [x] Captures Playwright (accueil, rapports, ajout, catégories) × 9 thèmes.
- [x] APK release `offline` + `online` signés (clé locale hors Git).
- [ ] Rapport de confidentialité (fait), revue de code (en cours), README (fait), résumé final.
