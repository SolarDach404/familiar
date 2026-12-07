# Prompt : mon application de gestion d'argent, privée et sans pub

> Mode d'emploi : copie tout ce qui se trouve sous la ligne dans Claude Code, lancé dans un dossier vide.
> Copie aussi le dossier `appli-budget/` (avec `reference/` et `SPEC_IMPORT_MMBACKUP.md`) dans ce dossier.
> Avant d'envoyer, remplis la section « 9. Mon thème ».

---

## 1. Objectif
Construis une application Android de gestion d'argent **personnelle, hors ligne, sans publicité et sans aucun pistage**.
Elle reprend les fonctions de l'appli « Gestion budget - dépenses » (package `ru.innim.my_finance`) que j'utilise aujourd'hui, et elle sait **importer ses sauvegardes `.mmbackup`**.
Ne reprends ni son nom, ni son logo, ni ses visuels : seulement les fonctions.
L'appli doit rester facile à modifier : changer le thème, ajouter une fonction, faire évoluer la base.

## 2. Documents fournis (à lire en premier)
- `appli-budget/SPEC_IMPORT_MMBACKUP.md` : format complet du `.mmbackup`, analysé sur ma vraie sauvegarde.
- `appli-budget/reference/mmbackup_reader.py` : **spécification exécutable** de l'import. Ta version Dart doit donner exactement les mêmes résultats.
- `appli-budget/reference/fixtures/fake_v35.mmbackup` : fausse sauvegarde avec des données inventées et les cas limites. C'est la base des tests.
- `appli-budget/reference/make_fake_backup.py` : générateur de cette fausse sauvegarde (à enrichir si besoin).
- Ma vraie sauvegarde n'est **jamais** mise dans le dépôt. Je la testerai moi-même dans l'appli.

Commande de contrôle : `python3 -I appli-budget/reference/mmbackup_reader.py <fichier>`.

## 3. Règles non négociables (confidentialité)
1. **Zéro SDK** de pub, d'analytics, de crash-reporting ou de connexion : pas de Firebase, Google Play Services, AdMob, Facebook, Sentry, etc.
2. **Pas de compte, pas de serveur, pas de cloud imposé.** Toutes les données restent sur le téléphone.
3. Deux *flavors* Android :
   - `offline` (par défaut) : **aucune** permission `INTERNET` dans le manifest final.
   - `online` : ajoute `INTERNET` uniquement pour le module taux de change. Ce module est désactivé tant que je ne l'active pas. Il appelle une API publique sans clé (taux BCE, par ex. Frankfurter) et n'envoie que les codes devise.
4. Base de données chiffrée. Clé aléatoire stockée dans le Keystore Android (`flutter_secure_storage`).
5. `android:allowBackup="false"`, et pas de sauvegarde automatique Google des données de l'appli.
6. Captures d'écran bloquées dans l'aperçu des applis récentes (`FLAG_SECURE`), réglable.
7. Un script `tool/privacy_check.sh`, lancé en CI et avant chaque livraison, qui :
   - liste les permissions de l'APK final (`aapt2 dump permissions` ou `apkanalyzer`) et échoue si `INTERNET` apparaît dans `offline` ;
   - échoue si `pubspec.lock` contient un paquet interdit (liste noire : firebase, google_mobile_ads, sentry, appsflyer, facebook, amplitude, mixpanel…) ;
   - affiche toutes les dépendances directes et transitives pour que je puisse les relire.

## 4. Stack technique
Avant d'écrire du code qui utilise une librairie, **vérifie sa doc et sa version stable actuelle** (pub.dev ou Context7). Ne te fie pas à ta mémoire.
- **Flutter** stable et Dart à jour. Android d'abord (minSdk raisonnable, à justifier). iOS possible plus tard sans réécriture.
- **drift** pour SQLite, avec migrations `stepByStep` générées par `drift_dev` et tests de migration générés (`drift_dev schema generate`).
- **Chiffrement** : depuis drift 2.32, on passe par les *hooks* du paquet `sqlite3` avec `source: sqlite3mc` (SQLite3MultipleCiphers). `sqlcipher_flutter_libs` n'est plus nécessaire. Vérifie au démarrage, avec `PRAGMA cipher`, que la version chiffrée est bien chargée.
- **Riverpod** pour l'état, **go_router** pour la navigation.
- Graphiques : `fl_chart` (ou équivalent sans réseau).
- `local_auth` (empreinte) et `flutter_local_notifications` (rappels locaux).
- `archive` pour lire le ZIP. `cryptography` pour le chiffrement des sauvegardes.
- `intl` pour formater les montants, les dates et le français. Toutes les chaînes passent par l'i18n (ARB) : français d'abord, anglais possible.

## 5. Architecture (pour pouvoir modifier facilement)
```
lib/
  core/        # argent (Money en centimes), dates, erreurs, utilitaires
  data/        # base drift, tables, DAO, migrations, dépôts
  features/
    accounts/ transactions/ transfers/ categories/ dashboard/ reports/
    budgets/ recurring/ forecast/ currencies/ security/ backup/
    import_legacy/   # import .mmbackup
    import_csv/      # import CSV/Excel générique
    settings/
  theme/       # TOUT le visuel : tokens, ThemeData clair/sombre, icônes
  l10n/
```
- Chaque fonction est un dossier autonome (UI, état, logique). Elle ne dépend que de `core/` et `data/`.
- Type `Money` = entier de centimes + code devise. **Aucun `double` pour l'argent.** Les conversions de devise arrondissent au centime, au demi supérieur.
- Écris un `CLAUDE.md` à la racine : conventions, commandes (build, test, génération de code), « comment ajouter une fonction », « comment ajouter une migration », « comment changer le thème ».
- `README.md` destiné à moi : installer, compiler, signer l'APK, sauvegarder.

## 6. Modèle de données (proposition à me faire valider)
Pars des entités de l'ancienne appli et ajoute ce qui manque :
- `accounts` : id, nom, icône, couleur, devise, inclus dans le total (oui/non), archivé, favori, position, note, `legacyUid`.
- `categories` : id, nom, type (dépense/revenu), icône, couleur, **parent_id (sous-catégories)**, budget mensuel, archivée, position, `legacyUid`, `legacyIconKey`.
- `transactions` : id, type, compte, catégorie (optionnelle), montant dans la devise du compte, montant et devise d'origine (optionnels), date, note, **statut (payée / prévue)**, lien vers une récurrence, `legacyUid`, created, modified.
- `transfers` : id, compte source, compte destination, montant envoyé, montant reçu, devises, date, note, `legacyUid`.
- `recurring_rules` : modèle d'opération + règle de répétition (jour, semaine, mois, année, personnalisé), début, fin, heure du rappel, mode (auto / rappel à confirmer).
- `budgets` : par catégorie et par période (mois par défaut).
- `rates`, `settings`, `tags` (optionnel).

## 7. Fonctions
1. **Ajout rapide** : montant (clavier numérique intégré avec calcul `+ − × ÷`), catégorie (les plus utilisées en premier), compte, date, note. 3 touches maximum dans le cas courant.
2. **Comptes** : solde de chaque compte et total (sans les comptes exclus). Archivage.
3. **Virements** entre comptes, y compris entre deux devises (montant reçu saisi ou calculé).
4. **Catégories et sous-catégories** : modèles prêts à l'emploi, création, modification, fusion, réordonnancement par glisser-déposer, icône et couleur au choix.
5. **Accueil** : solde, graphique en anneau des dépenses ou revenus par catégorie, sélecteur de période. Glisser à gauche ou à droite pour passer d'une période à l'autre, **y compris dans le futur**.
6. **Rapports** : jour, semaine, mois, année ou période libre ; par catégorie et par compte. Tri par date ou montant. Courbe d'évolution du solde. Comparaison avec la période précédente.
7. **Mois personnalisé** : le mois peut commencer un autre jour que le 1er (par ex. le jour de la paie).
8. **Multi-devise** : devise principale, opérations en devise étrangère, taux manuels, et taux en ligne dans le flavor `online`.
9. **Paiements récurrents** : automatiques (l'opération se crée seule) ou en rappel (notification locale à confirmer).
10. **Opérations prévues / en attente** : elles comptent dans la prévision, pas dans le solde réel. Un bouton « marquer payée ».
11. **Prévision** : solde prévu à une date future, à partir des récurrences et des opérations prévues.
12. **Budgets** par catégorie : barre de progression et alerte locale à 80 % puis à 100 %.
13. **Recherche et filtres** : texte, montant min/max, catégorie, compte, période, statut.
14. **Sécurité** : code PIN et/ou empreinte au lancement et au retour de l'arrière-plan, avec délai réglable.
15. **Rappel quotidien** « Pense à noter tes dépenses », heure réglable.

## 8. Import, export et sauvegarde
### 8.1 Import `.mmbackup` (priorité n°1)
Implémente `features/import_legacy/` en suivant **exactement** `SPEC_IMPORT_MMBACKUP.md` et `reference/mmbackup_reader.py` :
- lecture seule du fichier choisi (sélecteur de fichiers Android, sans permission de stockage large) ;
- ne lire **que** les tables listées. Ne jamais lire ni garder `user`, `user_profile`, `sync_*` ou `in_remote_settings` ;
- **écran d'aperçu** : nombre de comptes, catégories, opérations, virements et rappels ; noms des catégories par défaut modifiables (titre vide → nom déduit de l'icône) ; association des icônes de l'ancienne appli aux icônes Material, elle aussi modifiable ; résultat du contrôle des soldes compte par compte ;
- import dans **une seule transaction** de base : tout ou rien ;
- réimport sans doublons grâce à `legacyUid` ;
- les opérations sans catégorie vont dans « Sans catégorie » ;
- `PRAGMA user_version` ≠ 35 → avertissement clair, puis tentative d'import ;
- **tests Dart** sur `fake_v35.mmbackup`, avec des résultats identiques à ceux du script Python (mêmes nombres, mêmes soldes, mêmes cas limites). Ajoute un test « fichier corrompu » et un test « pas un ZIP ».

### 8.2 Import CSV / Excel générique
Écran de correspondance des colonnes (date, montant, type, catégorie, compte, note). Format de date et séparateur décimal détectés, puis confirmés par moi.

### 8.3 Sauvegarde de la nouvelle appli
- Format `.budgetbackup` = ZIP contenant `data.json` (avec `schemaVersion`) et `manifest.json` (date, version de l'appli, SHA-256 de `data.json`).
- Chiffrement optionnel par mot de passe : AES-256-GCM, clé dérivée avec Argon2id (ou PBKDF2-SHA256 avec ≥ 600 000 itérations si Argon2id n'est pas dispo).
- Sauvegarde automatique (quotidienne ou hebdomadaire) dans un dossier que je choisis (Storage Access Framework). Nombre de copies conservées réglable.
- Restauration avec aperçu et confirmation, après avoir fait automatiquement une sauvegarde de l'état actuel.
- Test « aller-retour » : export → import → données identiques.
- Export CSV et Excel des opérations filtrées.

## 9. Mon thème (à remplir)
- Couleurs principales : `[ex. #… / #…]`
- Ambiance : `[ex. minimaliste, pastel, néon, sombre élégant…]`
- Police : `[ex. Inter, Poppins…]`, à embarquer dans l'appli (aucune police chargée depuis Internet)
- Forme : `[arrondis forts / carrés]`, style d'icônes `[outlined / filled / rounded]`
- Applis dont j'aime le style : `[…]`

Règles :
- Tout le visuel vient de `lib/theme/` (design tokens + `ThemeData` clair et sombre + « suivre le système »).
- Changer `lib/theme/tokens.dart` doit suffire à changer tout le style. **Aucune couleur en dur dans les écrans.**
- Contrastes WCAG AA, tailles de police système respectées, libellés d'accessibilité sur les icônes.
- Une page « Galerie du thème » cachée dans les réglages, qui montre tous les composants pour vérifier un thème d'un coup d'œil.

## 10. Méthode de travail
1. **Phase 0, analyse** : lis les documents fournis et lance le script Python sur la fixture. Propose-moi ensuite le schéma de base et la liste exacte des dépendances (avec ce que fait chacune). **Attends ma validation.**
2. **Phases suivantes**, dans cet ordre :
   1. base de données, `Money`, migrations ;
   2. comptes, opérations, virements ;
   3. catégories ;
   4. **import `.mmbackup`** ;
   5. accueil et graphiques ;
   6. rapports et recherche ;
   7. récurrences, opérations prévues, prévision ;
   8. budgets ;
   9. sécurité ;
   10. sauvegarde et export ;
   11. thème ;
   12. flavor `online` (taux de change).
3. Pour chaque phase :
   - tests unitaires et tests de widgets écrits **avant ou avec** le code, tous verts ;
   - `flutter analyze` sans avertissement ;
   - `tool/privacy_check.sh` vert ;
   - un APK debug installable, et un résumé court de ce qui a changé et de ce qui reste à faire.
4. Si une info manque (format des paiements récurrents de l'ancienne appli, par exemple), **demande-moi** plutôt que d'inventer. Je peux faire une nouvelle sauvegarde qui contient l'élément.
5. À la fin : checklist de livraison (signature de l'APK release, ProGuard/R8, version), et rapport de confidentialité final (permissions, dépendances, appels réseau possibles).
