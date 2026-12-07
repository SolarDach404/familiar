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
