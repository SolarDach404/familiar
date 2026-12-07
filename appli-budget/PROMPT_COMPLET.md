# Mon application de gestion d'argent : privée, sans pub, avec import de mes anciennes sauvegardes

## 1. Ce que je veux
Construis-moi une application Android de gestion d'argent :
- **sans aucune publicité** ;
- **sans pistage** : aucun SDK de pub, d'analytics, de crash-reporting ou de connexion (pas de Firebase, Google Play Services, AdMob, Facebook, Sentry, AppsFlyer, Mixpanel…) ;
- **mes données ne quittent jamais mon téléphone** : pas de compte, pas de serveur, pas de cloud imposé ;
- elle reprend les fonctions de l'appli que j'utilise aujourd'hui, « Gestion budget - dépenses » (Google Play, package `ru.innim.my_finance`), sans reprendre son nom, son logo ni ses visuels ;
- elle **relit et importe mes sauvegardes `.mmbackup`** de cette appli (format décrit en section 7) ;
- elle utilise **mon thème** (section 9), et je dois pouvoir le changer facilement ;
- je dois pouvoir **ajouter ou modifier des fonctions** plus tard sans tout casser.

Parle-moi en français, simplement : je ne suis pas développeur professionnel.

## 2. Règles de confidentialité (non négociables)
1. Deux versions de l'appli (*flavors* Android) :
   - `offline` (par défaut) : **aucune permission `INTERNET`** dans le manifest final ;
   - `online` : ajoute `INTERNET` uniquement pour récupérer les taux de change. Cette option est désactivée tant que je ne l'active pas. Elle passe par une API publique sans clé (taux BCE, ex. Frankfurter) et n'envoie que des codes devise.
2. Base de données chiffrée. La clé est aléatoire et rangée dans le Keystore Android (`flutter_secure_storage`).
3. `android:allowBackup="false"` : pas de copie automatique chez Google.
4. Aperçu masqué dans les applis récentes (`FLAG_SECURE`), désactivable dans les réglages.
5. Script `tool/privacy_check.sh`, lancé à chaque livraison, qui :
   - échoue si l'APK `offline` contient la permission `INTERNET` (`aapt2 dump permissions` ou `apkanalyzer`) ;
   - échoue si `pubspec.lock` contient un paquet de pub ou de pistage (firebase, google_mobile_ads, sentry, appsflyer, facebook, amplitude, mixpanel…) ;
   - affiche toutes les dépendances, pour que je puisse les relire.
6. À la fin, rédige un rapport de confidentialité : permissions avec la raison de chacune, dépendances avec leur rôle, et tous les appels réseau possibles.

## 3. Stack technique
**Avant d'utiliser une librairie, vérifie sa doc et sa version stable actuelle** (pub.dev ou Context7), ne te fie pas à ta mémoire.
- **Flutter** stable et Dart. Android d'abord ; iOS doit rester possible plus tard sans réécriture.
- **drift** (SQLite) avec migrations `stepByStep` générées par `drift_dev` et tests de migration générés (`drift_dev schema generate`).
- **Chiffrement** : depuis drift 2.32, on configure les *hooks* du paquet `sqlite3` avec `source: sqlite3mc` (SQLite3MultipleCiphers). `sqlcipher_flutter_libs` n'est plus nécessaire. Vérifie au démarrage, avec `PRAGMA cipher`, que la version chiffrée est bien chargée.
- **Riverpod** (état), **go_router** (navigation), **fl_chart** (graphiques).
- **local_auth** (empreinte), **flutter_local_notifications** (rappels 100 % locaux).
- **archive** (ZIP), **cryptography** (chiffrement des sauvegardes), **intl** + fichiers ARB (français d'abord, anglais possible).
- Polices **embarquées** dans l'appli : rien n'est chargé depuis Internet.

## 4. Architecture (pour modifier facilement plus tard)
```
lib/
  core/        # Money (centimes + devise), dates, erreurs, utilitaires
  data/        # base drift, tables, DAO, migrations, dépôts
  features/
    accounts/ transactions/ transfers/ categories/ dashboard/ reports/
    budgets/ recurring/ forecast/ currencies/ security/ backup/
    import_legacy/  import_csv/  settings/
  theme/       # TOUT le visuel
  l10n/
tool/          # privacy_check.sh, make_fake_mmbackup.py, mmbackup_reader.py
test/fixtures/ # fausses sauvegardes (données inventées)
```
- Chaque fonction est un dossier autonome. Elle dépend seulement de `core/` et `data/`.
- **L'argent est toujours un entier de centimes + un code devise. Jamais de `double`.** Les conversions arrondissent au centime le plus proche, et un demi-centime est arrondi vers le haut.
- Crée un `CLAUDE.md` à la racine : conventions, commandes (build, test, génération de code), et les marches à suivre « ajouter une fonction », « ajouter une migration », « changer le thème ».
- Crée un `README.md` pour moi : comment compiler, installer, signer l'APK, sauvegarder et restaurer.

## 5. Modèle de données (à me proposer avant de coder)
- `accounts` : id, nom, icône, couleur, devise, inclus dans le total, archivé, favori, position, note, `legacyUid`.
- `categories` : id, nom, type (dépense/revenu), icône, couleur, `parentId` (sous-catégories), budget mensuel, archivée, position, `legacyUid`, `legacyIconKey`.
- `transactions` : id, type, compte, catégorie (optionnelle), montant dans la devise du compte, montant et devise d'origine (optionnels), date, note, statut (payée / prévue), lien vers une récurrence, `legacyUid`, created, modified.
- `transfers` : id, compte source, compte destination, montant envoyé, montant reçu, devises, date, note, `legacyUid`.
- `recurring_rules` : modèle d'opération, fréquence (jour / semaine / mois / année / personnalisée), début, fin, heure, mode (automatique / rappel à confirmer).
- `budgets`, `rates`, `settings`.

## 6. Fonctions
1. **Ajout rapide** en 3 touches maximum : montant (clavier intégré qui calcule `+ − × ÷`), catégorie (les plus utilisées en premier), compte, date, note.
2. **Comptes** : solde de chaque compte, total général sans les comptes exclus, archivage.
3. **Virements** entre comptes, y compris entre deux devises.
4. **Catégories et sous-catégories** : modèles prêts à l'emploi ; créer, modifier, fusionner, réordonner par glisser-déposer ; icône et couleur au choix.
5. **Accueil** : solde, anneau des dépenses ou revenus par catégorie, sélecteur de période. On glisse pour passer d'une période à l'autre, **y compris vers les mois futurs**.
6. **Rapports** : jour, semaine, mois, année ou période libre ; par catégorie et par compte ; tri par date ou par montant ; courbe du solde ; comparaison avec la période précédente.
7. **Mois personnalisé** : le mois peut commencer le jour de la paie.
8. **Multi-devise** : une devise principale, des opérations en devise étrangère, des taux manuels (et des taux en ligne dans `online`).
9. **Paiements récurrents** : automatiques, ou en rappel avec une notification à confirmer.
10. **Opérations prévues / en attente** : elles comptent dans la prévision mais pas dans le solde réel. Un bouton « marquer payée ».
11. **Prévision** du solde à une date future.
12. **Budgets** par catégorie : barre de progression, alerte à 80 % puis à 100 %.
13. **Recherche et filtres** : texte, montant, catégorie, compte, période, statut.
14. **Verrouillage** par code PIN et/ou empreinte, au lancement et au retour dans l'appli, avec un délai réglable.
15. **Rappel quotidien** « Pense à noter tes dépenses », à l'heure de mon choix.

## 7. Import de mes sauvegardes `.mmbackup` (PRIORITÉ N°1)
Format analysé sur une vraie sauvegarde (appli 1.15.0). Les soldes recalculés ont été vérifiés et sont exacts.

### 7.1 Enveloppe
- Octets 0 à 7 : huit `0x08` (en-tête propriétaire). Ensuite vient une **archive ZIP standard**. Pour être robuste, cherche le premier `PK\x03\x04` et ouvre le ZIP à partir de là.
- Contenu du ZIP :
  - `MyFinance.db` : **SQLite 3 non chiffré**, `PRAGMA user_version = 35` ;
  - `backup_meta` : `{"version":1,"hash":"…"}`. Ce hash n'est pas le SHA-256 de la base : on l'ignore.

### 7.2 Conventions
- Montants : **entiers en centimes** (`2160` = 21,60 €).
- `date` d'une opération : `YYYY-MM-DD`. `created`, `modified`, `lastUse` : ISO-8601 UTC.
- Couleurs : entier ARGB 32 bits (`4288394894` = `0xFF9C27B0`), utilisable directement avec `Color(int)`.
- `isRemoved = 1` : ligne supprimée, à ignorer, **y compris dans `sync_link`**.
- `uid` : UUID texte. Le compte principal a l'uid `main`.

### 7.3 Tables à lire
- **`account`**(uid, title, icon, color, currencyCode, comment, ignoreInBalance, isActive, isRemoved, position, isArchived, isFavorite, created, modified).
  - Icônes vues : `bank`, `cards`, `cash`.
  - `ignoreInBalance = 1` : compte exclu du total.
- **`account_balance`**(uid, value) : solde stocké en centimes. Sert **uniquement à vérifier** l'import.
- **`category`**(uid, title, type `Expense`|`Income`, icon, color, useCount, lastUse, isRemoved, limitAmount, position, isArchived).
  - **`title` vide = catégorie d'origine de l'appli** : son nom se déduit de l'icône (tableau modifiable, section 7.6).
  - `limitAmount` : budget en centimes (`0` = pas de budget). Probablement mensuel.
  - Pas de sous-catégories dans l'ancien format.
- **`transaction`**(uid, created, modified, type, amountInDefaultCurrency, amountInRealCurrency, realCurrencyCode, amountInAccountCurrency, accountCurrencyCode, date, comment, v, isRemoved).
  - Le solde se calcule avec `amountInAccountCurrency`.
  - `realCurrencyCode` et `amountInRealCurrency` ne sont remplis que si l'opération a été saisie dans une autre devise.
  - `comment` peut contenir des sauts de ligne.
- **`transfer`**(uid, created, modified, fromAmount, fromCurrencyCode, toAmount, toCurrencyCode, date, comment, isRemoved).
  - **`toAmount` est NULL si les deux comptes ont la même devise** : dans ce cas, `toAmount = fromAmount`.
- **`sync_link`**(entityType, entityUid, otherType, otherUid, modified, isRemoved) : **c'est cette table qui relie les éléments entre eux.**
  - `Transaction` → `Account` : compte de l'opération (toujours présent).
  - `Transaction` → `Category` : catégorie. **Elle peut manquer** : ces opérations vont dans « Sans catégorie ».
  - `Transfer` → `FromAccount` et `Transfer` → `ToAccount`.
  - Si plusieurs liens actifs existent pour la même opération, garder le plus récent (`modified`).
- **`reminding`**(uid, title, text, period, transactionType, startDate, endDate, time, amount, enabled, addAutomatically, remindingType, standardUid, customPeriodData).
  - Seule valeur observée : un rappel quotidien (`period='Day'`, `time='20:0'` au format `H:m`, `remindingType='reminding'`).
  - **Le format des paiements récurrents n'est pas connu** : demande-moi une sauvegarde qui en contient, n'invente pas.
- **`rates`**(fromCurrencyCode, toCurrencyCode, modified, value), et **`syncable_settings`** (clé `defaultCurrencyCode`, ex. `EUR`).

### 7.4 Tables à NE JAMAIS lire ni garder
`user`, `user_profile` (e-mail, nom, identifiant Google), `sync_action`, `sync_data` (jeton de synchronisation), `sync_file`, `sync_persistent`, `in_remote_settings` (configuration de pub), `app_notifications_*`, `android_metadata`.

### 7.5 Contrôle d'intégrité obligatoire
Pour chaque compte :
```
Σ revenus − Σ dépenses + Σ virements reçus − Σ virements envoyés == account_balance.value
```
Il n'y a **pas** de solde initial séparé. En cas d'écart, affiche-le et bloque l'import. Je peux forcer l'import si je le décide en connaissant l'écart.
Résultat attendu sur ma vraie sauvegarde : 3 comptes, 21 catégories, 156 opérations, 18 virements, 1 rappel, 9 opérations sans catégorie. Soldes : Compte chèque 11,86 €, Livret 700,00 €, Cash 21,50 €.

### 7.6 Noms proposés pour les catégories d'origine (modifiables à l'aperçu)
- Dépenses : heart → Santé, purse → Achats, home → Logement, cafe → Café & restaurant, education → Éducation, present → Cadeaux, products → Courses, family → Famille, sport → Sport, transport → Transport, other → Autre.
- Revenus : prepaid → Salaire, present → Cadeaux reçus, bank → Intérêts, other → Autre.
- Associe aussi chaque icône de l'ancienne appli à une icône Material. Cette correspondance doit pouvoir être modifiée.

### 7.7 Comportement de l'import
- Je choisis le fichier avec le sélecteur Android (pas de permission de stockage large). Le fichier est ouvert **en lecture seule**.
- **Écran d'aperçu** : nombre d'éléments, noms des catégories modifiables, soldes contrôlés compte par compte, avertissements.
- Import **en une seule transaction** de base de données : tout est importé, ou rien.
- **Réimport sans doublons** : on retrouve chaque élément par son `legacyUid`.
- Si `user_version` ≠ 35 : avertissement clair, puis tentative d'import.
- Écris aussi `tool/mmbackup_reader.py`, un lecteur de référence en Python sans dépendance, et `tool/make_fake_mmbackup.py`, qui fabrique une fausse sauvegarde avec des données inventées et tous les cas limites : catégorie d'origine, opération supprimée, lien de catégorie annulé, opération sans catégorie, virement même devise, virement multi-devise, compte en USD.
- Les **tests Dart** de l'import doivent donner exactement les mêmes résultats que le lecteur Python sur cette fausse sauvegarde. Ajoute aussi un test « pas un ZIP » et un test « base corrompue ».
- **Ma vraie sauvegarde n'est jamais copiée dans le projet ni dans Git.** Ajoute `*.mmbackup` au `.gitignore`, sauf `test/fixtures/`.

### 7.8 Import CSV / Excel générique
Écran de correspondance des colonnes (date, montant, type, catégorie, compte, note). Format de date et séparateur décimal détectés automatiquement, puis confirmés par moi.

## 8. Sauvegardes de la nouvelle appli
- Format `.budgetbackup` : un ZIP contenant `data.json` (avec `schemaVersion`) et `manifest.json` (date, version de l'appli, SHA-256 de `data.json`).
- Mot de passe optionnel : AES-256-GCM, clé dérivée avec Argon2id (ou PBKDF2-SHA256 à 600 000 itérations ou plus).
- Sauvegarde automatique quotidienne ou hebdomadaire dans un dossier que je choisis. Nombre de copies gardées réglable.
- Restauration avec aperçu. Avant de restaurer, l'appli sauvegarde automatiquement l'état actuel.
- Test « aller-retour » : export, import, puis vérification que les données sont identiques.
- Export CSV et Excel des opérations filtrées.

## 9. Mon thème
- Couleurs principales : `[À REMPLIR, ex. #6C5CE7 violet / #00B894 vert]`
- Ambiance : `[À REMPLIR, ex. minimaliste, pastel, sombre élégant, néon…]`
- Police : `[À REMPLIR, ex. Inter, Poppins…]`
- Formes : `[À REMPLIR : très arrondi / carré]`. Icônes : `[outlined / filled / rounded]`
- Applis dont j'aime le style : `[À REMPLIR]`

Si un champ est vide, propose-moi 3 directions visuelles (palette + exemple d'écran d'accueil) et attends mon choix.

Règles :
- Tout le visuel vient de `lib/theme/` : design tokens, `ThemeData` clair et sombre, option « suivre le système ».
- **Modifier `lib/theme/tokens.dart` doit suffire à changer tout le style. Aucune couleur en dur dans les écrans.**
- Contrastes WCAG AA, respect de la taille de texte du système, libellés d'accessibilité sur les icônes.
- Une page « Galerie du thème » dans les réglages affiche tous les composants, pour vérifier un thème d'un coup d'œil.

## 10. Méthode de travail
1. **Phase 0** : propose-moi le schéma de base, la liste des dépendances (avec le rôle de chacune) et 3 maquettes d'écran d'accueil selon mon thème. **Attends ma validation avant de coder.**
2. Construis ensuite dans cet ordre :
   1. base de données, `Money`, migrations ;
   2. comptes, opérations, virements ;
   3. catégories ;
   4. **import `.mmbackup`** ;
   5. accueil et graphiques ;
   6. rapports et recherche ;
   7. récurrences, opérations prévues, prévision ;
   8. budgets ;
   9. verrouillage ;
   10. sauvegardes et export ;
   11. thème final ;
   12. version `online` (taux de change).
3. Pour **chaque phase** :
   - tests écrits avec le code, tous verts ;
   - `flutter analyze` sans avertissement ;
   - `tool/privacy_check.sh` vert ;
   - un APK debug que je peux installer ;
   - un résumé court en français : ce qui est fait, comment le tester sur mon téléphone, ce qui reste.
4. Si une information manque, **pose-moi la question** au lieu d'inventer.
5. À la fin, donne-moi :
   - la marche à suivre pour signer et installer l'APK release ;
   - le rapport de confidentialité ;
   - un guide court : « comment je demande à Claude d'ajouter une fonction » et « comment je change mon thème ».
