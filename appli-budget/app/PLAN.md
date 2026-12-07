# Plan de construction — appli budget privée

Source : `appli-budget/PROMPT_FINAL.md` (+ `PROMPT_COMPLET.md`, `SPEC_IMPORT_MMBACKUP.md`).
Chaque case cochée = tests verts + `flutter analyze` propre + `tool/privacy_check.sh` vert + commit poussé.

## Étape 0 — Préparation
- [x] Lire le cahier des charges, la spec d'import, le lecteur Python, le dashboard (`style.css`, `app.js`).
- [x] Tests Python de référence verts (`python3 -I -m unittest discover -s appli-budget/reference/tests`).
- [ ] Installer Flutter stable, JDK 21, SDK Android ; `flutter doctor` ; APK « hello world ».
- [ ] Noter la recette d'installation (`tool/install_toolchain.sh`).

## Étape 1 — Fondations
- [ ] Projet Flutter `appli-budget/app` (package `fr.familiar.budget`), flavors `offline` / `online`.
- [ ] `core/` : `Money` (centimes + devise, arrondi demi-centime vers le haut), dates (mois personnalisé), erreurs.
- [ ] `data/` : base drift chiffrée (sqlite3mc), tables, DAO, migrations `stepByStep`, schéma exporté + test de migration.
- [ ] `tool/privacy_check.sh`.

## Étape 2 — Comptes, opérations, virements
- [ ] Dépôts + tests (soldes, total hors comptes exclus, virements multi-devises).

## Étape 3 — Catégories (prioritaire)
- [ ] Créer, renommer, supprimer avec réaffectation, fusionner, archiver, réordonner, sous-catégories (1 niveau).
- [ ] Icônes Material (~100, par thème, avec recherche), couleurs, budget mensuel.
- [ ] Création à la volée depuis l'ajout rapide.
- [ ] Modèles au premier lancement (sauf import d'abord).
- [ ] Tests : création, renommage, suppression+réaffectation, fusion, sous-catégorie, totaux incluant sous-catégories.

## Étape 4 — Import `.mmbackup` (prioritaire)
- [ ] Lecteur Dart (en-tête, ZIP, SQLite lecture seule, liens `sync_link`, tables privées jamais lues).
- [ ] Contrôle d'intégrité des soldes, blocage + forçage.
- [ ] Aperçu (compteurs, noms modifiables, soldes, avertissements), import en une transaction, réimport sans doublon.
- [ ] Tests : mêmes résultats que le lecteur Python sur la fausse sauvegarde, « pas un ZIP », « base corrompue ».
- [ ] `tool/mmbackup_reader.py`, `tool/make_fake_mmbackup.py`.

## Étape 5 — Thèmes Familiar (prioritaire)
- [ ] 9 thèmes à l'identique + Perso, tokens par thème, `ThemeExtension` (verre, lueurs).
- [ ] Fond animé (3 lueurs), coupé si « réduire les animations » ou mode économie.
- [ ] Fonds d'écran intégrés + import (8 max) + voile.
- [ ] Éditeur « Style » : 8 couleurs, Surprise me, code `FD-` compatible, couleurs du fond, thème selon l'heure, thème suivant.
- [ ] Galerie du thème. Test de contraste WCAG AA.

## Étape 6 — Accueil et graphiques
- [ ] Solde, anneau par catégorie, sélecteur de période glissable (mois futurs compris).

## Étape 7 — Rapports et recherche
- [ ] Périodes, par catégorie/compte, tri, courbe du solde, comparaison période précédente.
- [ ] Recherche et filtres.

## Étape 8 — Récurrences, prévues, prévision
- [ ] Règles récurrentes (auto / rappel), opérations prévues + « marquer payée », prévision à une date.

## Étape 9 — Budgets
- [ ] Progression, alertes 80 % / 100 %.

## Étape 10 — Verrouillage
- [ ] PIN + empreinte, délai réglable, `FLAG_SECURE` désactivable.

## Étape 11 — Sauvegardes et export
- [ ] `.budgetbackup` (ZIP data.json + manifest.json SHA-256), mot de passe AES-256-GCM + PBKDF2/Argon2id.
- [ ] Sauvegarde auto, rotation, restauration avec aperçu + sauvegarde préalable. Test aller-retour.
- [ ] Export CSV / Excel. Import CSV générique.

## Étape 12 — Version `online`
- [ ] Taux BCE (Frankfurter), désactivés par défaut, flavor `online` seule avec `INTERNET`.

## Étape 13 — Livraison
- [ ] Captures Playwright (accueil, rapports, ajout, catégories) × 9 thèmes.
- [ ] APK release `offline` + `online` signés (clé locale hors Git).
- [ ] Rapport de confidentialité, revue de code, README, résumé final.
