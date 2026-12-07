# Spécification du format `.mmbackup` (ancienne appli « Gestion budget - dépenses »)

Analysée le 2026-12-07 sur une vraie sauvegarde (appli 1.15.0, base `user_version` 35).
La spécification exécutable est `reference/mmbackup_reader.py` : en cas de doute, **c'est elle qui fait foi**.

## 1. Enveloppe

| Octets | Contenu |
|---|---|
| 0–7 | 8 octets `0x08` (en-tête propriétaire) |
| 8–fin | archive ZIP standard (deflate) |

Lecture robuste : chercher la première occurrence de `PK\x03\x04` et ouvrir le ZIP à partir de là.

Contenu du ZIP :
- `MyFinance.db` : base **SQLite 3 non chiffrée**, `PRAGMA user_version = 35`.
- `backup_meta` : `{"version":1,"hash":"<64 hex>"}`. Le hash n'est **pas** le SHA-256 de `MyFinance.db`. Il est ignoré à l'import.

## 2. Conventions
- **Montants** : entiers en **centimes** (`2160` = 21,60). Ne jamais utiliser de `double`.
- **Date d'opération** : `TEXT` `YYYY-MM-DD` (date locale, sans heure).
- **created / modified / lastUse** : ISO-8601 UTC (`2026-12-03T23:01:45.390Z`).
- **Couleurs** : entier ARGB 32 bits non signé (`4288394894` = `0xFF9C27B0`), directement utilisable avec `Color(int)`.
- **Suppression logique** : `isRemoved = 1` → ignorer la ligne. C'est vrai aussi pour `sync_link`.
- **Identifiants** : `uid` TEXT (UUID v4). Le compte principal a l'uid littéral `main`.

## 3. Tables à importer

### `account`
`uid, title, icon, color, currencyCode, comment, ignoreInBalance, isActive, isRemoved, position, isArchived, isFavorite, created, modified`
- `icon` observés : `bank`, `cards`, `cash`.
- `ignoreInBalance = 1` : le compte n'entre pas dans le solde total affiché (épargne, liquide…).

### `account_balance`
`uid, value` : solde stocké en centimes, dans la devise du compte. **Sert uniquement à vérifier l'import.**

### `category`
`uid, title, type, icon, color, useCount, lastUse, isRemoved, limitAmount, position, isArchived`
- `type` : `Expense` ou `Income`.
- **`title` vide** = catégorie par défaut de l'appli, traduite à l'écran à partir de l'`icon`. Il faut un tableau `(type, icon) → nom FR` modifiable dans l'aperçu (voir `DEFAULT_CATEGORY_NAMES` dans le script).
- `icon` observés : `heart home bank family sport bill prepaid other briefcase return purse present cafe money transport payment pot education products`.
- `limitAmount` : budget en centimes, `0` = aucun budget. On suppose un budget mensuel (à confirmer dans l'ancienne appli).
- Pas de sous-catégories dans le format observé.

### `transaction`
`uid, created, modified, type, amountInDefaultCurrency, amountInRealCurrency, realCurrencyCode, amountInAccountCurrency, accountCurrencyCode, date, comment, v, isRemoved`
- Le solde se calcule avec `amountInAccountCurrency` dans `accountCurrencyCode`.
- `realCurrencyCode` et `amountInRealCurrency` : renseignés seulement si l'opération a été saisie dans une autre devise que celle du compte. Sinon `NULL`.
- `amountInDefaultCurrency` : contre-valeur dans la devise principale (`syncable_settings.defaultCurrencyCode`).
- `comment` peut contenir des sauts de ligne.
- `v` = 2 partout (version interne de l'enregistrement).

### `transfer`
`uid, created, modified, fromAmount, fromCurrencyCode, toAmount, toCurrencyCode, date, comment, isRemoved`
- `toAmount` et `toCurrencyCode` sont `NULL` quand les deux comptes ont la même devise. Dans ce cas, `toAmount = fromAmount`.

### `sync_link` : **les relations**
`entityType, entityUid, otherType, otherUid, modified, isRemoved`, clé primaire sur les 4 premières colonnes.

| entityType | otherType | Sens |
|---|---|---|
| `Transaction` | `Account` | compte de l'opération (toujours présent) |
| `Transaction` | `Category` | catégorie (**peut manquer** : 9 opérations sur 156 → « Sans catégorie ») |
| `Transfer` | `FromAccount` | compte débité |
| `Transfer` | `ToAccount` | compte crédité |

Un lien `isRemoved = 1` a été annulé (changement de catégorie) : l'ignorer. Si plusieurs liens actifs existent, garder le plus récent (`modified`).

### `reminding`
`uid, title, text, period, transactionType, startDate, time, standardUid, enabled, isRemoved, amount, remindingType, endDate, addAutomatically, customPeriodData`
- Observé : `period = 'Day'`, `time = '20:0'` (`H:m` sans zéro devant), `remindingType = 'reminding'`, `standardUid = 'everyDayExpenses'`.
- Les paiements récurrents (`regular_payment_period`, `remindingType` ≠ `reminding`) n'ont **pas** été observés : leur format reste à confirmer avec une sauvegarde qui en contient.

### `rates`, `syncable_settings`, `colors`
- `rates(fromCurrencyCode, toCurrencyCode, modified, value)`.
- `syncable_settings` : clé `defaultCurrencyCode` (ex. `EUR`).
- `colors` : historique des couleurs choisies (optionnel).

## 4. Tables à NE JAMAIS importer (données personnelles et jetons)
`sync_action`, `sync_data` (contient `syncToken`, `userId`), `sync_file`, `sync_persistent`, `user`, `user_profile` (e-mail, nom, `googleId`), `in_remote_settings` (configuration de pub), `app_notifications_*`, `android_metadata`, `tag` (vide).

## 5. Contrôle d'intégrité obligatoire
Pour chaque compte non supprimé :

```
Σ Income.amountInAccountCurrency − Σ Expense.amountInAccountCurrency
+ Σ transfer.toAmount (ToAccount = compte) − Σ transfer.fromAmount (FromAccount = compte)
== account_balance.value
```

Il n'existe **pas** de solde initial séparé. Vérifié : égalité exacte sur les 3 comptes de la vraie sauvegarde.
Si un écart apparaît, l'afficher et bloquer l'import (sauf si l'utilisateur force l'import en connaissant l'écart).

## 6. Idempotence
Conserver l'`uid` d'origine (colonne `legacyUid`). Un second import met à jour les lignes existantes au lieu de créer des doublons.
