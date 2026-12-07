# Décisions prises en autonomie

Chaque décision : quoi, pourquoi. Les plus récentes en bas.

1. **Prompt trouvé sur une autre branche.** `appli-budget/` n'existait que sur `ccr-2f060d81-qaoxcd`. Je l'ai fusionnée (avance rapide) dans la branche de cette session, sans rien réécrire.
2. **Vraie sauvegarde absente** (`/root/.claude/uploads/.../MoneyManager_20261207T005458.mmbackup` n'existe pas dans ce conteneur). Les tests utilisent la fausse sauvegarde. Il faudra tester l'import avec la vraie sur le téléphone (aperçu d'import → chiffres attendus : 3 comptes, 21 catégories, 156 opérations, 18 virements, 1 rappel ; soldes 11,86 € / 700,00 € / 21,50 €).
3. **Réseau** : `dl.google.com` (SDK Android) était bloqué. Ajouté à la liste blanche de l'environnement « projet pc » avec `update_environment`, comme demandé.
4. **Versions figées (vérifiées sur pub.dev le 2026-12-07)** : Flutter 3.50.2 (Dart 3.14.2), drift 2.35, sqlite3 3.9, flutter_riverpod 3.5, go_router 18.1, fl_chart 1.3, local_auth 3.0, flutter_local_notifications 23.0, archive 4.7, cryptography 2.9, intl 0.20, flutter_secure_storage 11.2, file_picker 13.5.
5. **Chiffrement** : `hooks: user_defines: sqlite3: source: sqlite3mc` (doc drift « Encryption », vérifiée via Context7). Vérification `PRAGMA cipher` au démarrage.
6. **Pas de « Phase 0 » avec validation** : le prompt final demande de décider seul. Schéma et dépendances sont documentés dans `ARCHITECTURE.md` au lieu d'attendre une validation.
7. **Calm : fond intégré.** Le dashboard charge une photo Unsplash depuis Internet pour Calm ; c'est interdit ici. Calm utilise donc `vagues-noires.jpg` (intégré, sombre, proche de l'ambiance) comme fond par défaut.
8. **Verre par thème** : je reprends la valeur `--glass` exacte de chaque thème du `style.css` (ex. TTY 70 %, Contraste 92 %), pas une opacité unique, pour coller au dashboard. Le thème Perso utilise `bg2` à 60 %, comme `applyCustom()`.
9. **GitHub autorisé sur le réseau** : le chiffrement de la base (sqlite3mc) se télécharge depuis les « releases » GitHub au moment de la compilation. `github.com`, `objects.githubusercontent.com` et `release-assets.githubusercontent.com` ont été ajoutés à la liste blanche (compilation seulement ; l'appli, elle, n'accède jamais à Internet en version offline).
10. **Pas de paquet `excel`** : il exige `archive` 3, incompatible avec `archive` 4 (utilisé pour ZIP et `.mmbackup`). L'export `.xlsx` est écrit à la main (XML Office Open minimal, testé). **Import Excel** : non fait ; l'écran d'import demande un CSV (« Enregistrer sous → CSV » dans Excel). À ajouter si besoin (lecture XLSX = ZIP + XML, faisable avec `archive`).
11. **Chiffrement des sauvegardes : PBKDF2-HMAC-SHA256, 600 000 itérations** (minimum demandé), plutôt qu'Argon2id : le paquet `cryptography` en Dart pur rend Argon2id très lent sur téléphone d'entrée de gamme. AES-256-GCM, sel et nonce aléatoires, stockés dans le manifest.
12. **Thème Rose** : la couleur `mute` du dashboard (#8a6d79) ne passe pas WCAG AA sur les cartes ; elle est légèrement foncée (#866a76). Sur le fond nu elle reste à ~4,1:1 (texte secondaire seulement). Les autres thèmes sont identiques au `style.css`.
13. **Sauvegarde automatique** : dans l'espace privé de l'appli (`…/files/sauvegardes`), quotidienne ou hebdomadaire (hebdo par défaut), rotation (7 gardées par défaut). Elles sont **chiffrées** (AES-256-GCM) avec un secret aléatoire propre au téléphone, gardé par le Keystore (jamais de copie en clair à côté de la base chiffrée) ; elles ne se restaurent donc que sur ce téléphone. Elles protègent des erreurs, pas de la perte du téléphone : pour une copie ailleurs, il faut une « sauvegarde protégée par mot de passe » (le README le dit). Les sauvegardes de sécurité faites avant une restauration sont chiffrées de la même façon.
14. **Icônes de l'ancienne appli** : table de correspondance dans `lib/features/import_legacy/legacy_icons.dart` (modifiable). Icône inconnue → icône générique.
15. **Rappels de l'ancienne appli** : le rappel quotidien est repris (réglages). Les formats de rappel inconnus ne sont pas importés et sont signalés dans l'aperçu.
16. **Widgets partagés** dans `lib/features/common/` (montant, avatar de catégorie, barre de période…).
17. **Démo web** : `flutter build web` sert seulement aux captures Playwright. Base en mémoire (WASM), rien n'est gardé.
18. **Même identifiant Android pour offline et online** (`fr.familiar.perso.budget`) : on peut passer d'une version à l'autre sans perdre ses données (même clé de signature). On ne peut pas installer les deux en même temps.
19. **Solde de départ** : un nouveau compte peut recevoir un « Solde actuel » ; il devient une opération « Solde de départ » sans catégorie (comptée dans le solde, mais ni revenu ni dépense dans les rapports).
20. **Textes** : l'infrastructure ARB est en place (`lib/l10n/app_fr.arb`, `app_en.arb`) pour le nom de l'appli et la navigation. La plupart des textes des écrans sont encore écrits en français dans le code ; les déplacer dans l'ARB est un chantier mécanique noté pour plus tard.
21. **Notifications** : planifiées en mode « inexact » (pas de permission « alarmes exactes », qui est une permission sensible) : le rappel peut arriver avec quelques minutes de décalage.
22. **Clé de signature** : `android/budget-release.jks` + `android/key.properties`, générées dans le conteneur, ignorées par Git, envoyées à l'utilisateur pour qu'il les garde (sans elles, impossible de publier une mise à jour qui garde les données).
23. **Revue de code finale** (agent relecteur) : corrections appliquées —
    modification d'une opération en devise étrangère (plus de double conversion) ; sauvegardes auto chiffrées ;
    règle récurrente remise en marche = pas de rattrapage, règle créée dans le passé = question « ajouter les échéances passées ? » ;
    anti double-enregistrement dans l'ajout rapide ; copies des fichiers choisis effacées du cache ;
    compilation release refusée sans clé (plus de signature debug silencieuse) ; écran de verrouillage : touche « valider »,
    vérification hors du fil de l'interface, attente croissante après 5 codes faux ; recherche avec `%`/`_` ;
    premier lancement en une transaction ; notification annulée quand on supprime une règle.
24. **Réimport `.mmbackup`** : ce qui a déjà été importé n'est plus modifié (comptes, catégories, opérations, virements) ; seules les nouveautés sont ajoutées. Un nom de catégorie n'est changé que s'il a été corrigé dans l'aperçu. Une opération supprimée dans l'appli reviendrait (l'aperçu le dit).
25. **Laissé tel quel (mineur, noté)** : budgets de sous-catégories non convertis si plusieurs devises ; virements datés dans le futur comptés dans le solde du jour ; comptes créés par l'import CSV en EUR ; pas de détection de doublons au réimport CSV ; chiffrement d'une sauvegarde avec mot de passe (600 000 itérations) qui fige l'écran quelques secondes.
