# Budget : ton appli d'argent privée

Pas de pub, pas de compte, pas de pistage. Tes données restent sur ton téléphone (sauf si tu relies ton second cerveau),
dans une base chiffrée. Le style vient de ton appli Briefing.

## 1. Installer l'appli sur ton téléphone
1. Récupère le fichier `budget-offline.apk` (ou `budget-online.apk`, « Budget + », si tu veux
   les taux de change automatiques et le lien avec ton second cerveau).
2. Copie-le sur ton téléphone et touche-le.
3. Android demande d'autoriser l'installation depuis cette source : accepte.
4. Ouvre « Budget ».

Les deux versions peuvent être installées en même temps, mais elles ont chacune leurs données.

## 2. Importer ta sauvegarde de l'ancienne appli
1. Au premier lancement, choisis « Importer ma sauvegarde ».
   Plus tard : onglet **Plus** → « Importer mon ancienne appli (.mmbackup) ».
2. Choisis ton fichier `.mmbackup`.
3. L'appli montre un aperçu : comptes, catégories, nombre d'opérations, soldes.
   Tu peux renommer et changer les icônes avant d'importer.
4. Vérifie les soldes, puis touche « Importer ».

## 3. Changer de thème
Onglet **Plus** → **Style**.
- **Style de surface** : Nocturne, Plasma, Verre liquide, Neumorphisme, Porcelaine (clair).
- **Accent** : 7 couleurs de Briefing, ou **Perso** (tes 3 couleurs, « Surprends-moi »,
  ou les couleurs d'une photo).
- **Copier le code** (`BR-…`) pour garder ou partager un thème, **Coller un code** pour le reprendre.
- **Automatique** : suivre le mode clair/sombre du téléphone, ou changer selon l'heure.
- **Famille Familiar** : en haut, choisis « Familiar » pour retrouver les 9 thèmes de ton
  dashboard (Calm, Nuit, Papier, Braise, TTY, Océan, Forêt, Rose, Contraste), ton thème
  Perso (8 couleurs), « Surprends-moi », les fonds d'écran et le voile.
  Un code `FD-…` copié dans ton dashboard se colle dans l'appli, et inversement.

## 4. Sauvegarder
Onglet **Plus** → **Sauvegardes**.
- « Créer une sauvegarde » : un fichier `.budgetbackup`, chiffré si tu mets un mot de passe.
  **Ne perds pas ce mot de passe** : sans lui, le fichier ne s'ouvre pas.
- Sauvegardes automatiques : dans le dossier de l'appli (`Android/data/…/files/sauvegardes`).
  Copie-les de temps en temps sur ton PC.
- « Restaurer » remplace toutes les données (une copie de sécurité est faite avant).

## 5. Relier ton second cerveau (« Budget + » seulement)
1. Sur ton site : Réglages → « Relier Budget », puis copie le code.
2. Dans l'appli : **Plus** → **Second cerveau**, colle le code et touche « Relier ».

Ensuite chaque changement part tout seul vers ton site.

## 6. Demander une nouvelle fonction plus tard
Ouvre un nouveau fil dans ton projet Claude et écris par exemple :
« Dans l'appli budget (dépôt familiar, dossier appli-budget/app), ajoute … ».
Claude lit `POINT-DE-REPRISE.md` et `DECISIONS.md` pour savoir où on en est.

## Pour les développeurs
- Flutter 3.50, drift (SQLite chiffré), Riverpod, go_router, fl_chart.
- Tests : `flutter test`. Analyse : `flutter analyze`.
- APK signés : `tool/build_apks.sh`. Confidentialité : `tool/privacy_check.sh`.
- Démo web (données inventées) : `flutter build web --no-web-resources-cdn`,
  puis `?look=plasma&accent=neon&route=/reports`.
