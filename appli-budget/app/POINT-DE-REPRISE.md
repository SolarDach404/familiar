# Point de reprise

Mis à jour : 2026-12-07.
Branche : `claude/appli-budget-briefing` (dépôt SolarDach404/familiar).

## Fait et vérifié
- Toutes les fonctions de PROMPT_COMPLET / PROMPT_FINAL sauf l'APK (voir PLAN.md).
- Thèmes : famille Briefing (THEME_BRIEFING.md) + famille Familiar (9 thèmes du dashboard,
  code FD- compatible). Le dashboard lui-même n'est jamais modifié.
- `flutter analyze` : aucune erreur ni avertissement (seulement des infos « material.dart obsolète »).
- `flutter test` : 93 tests verts (import comparé au lecteur Python, catégories,
  sauvegardes, récurrences, CSV, contraste de chaque style × accent et de chaque thème Familiar).
- Tests Python de référence : verts.
- Démo web compilée et vérifiée par captures (5 styles, accueil / rapports / ajout / catégories).
- `tool/privacy_check.sh` : vert pour le code et les dépendances.

## Non vérifié
- **Compilation Android** : le conteneur de cette session ne joint pas dl.google.com
  (SDK Android). Config Gradle, manifeste, MainActivity écrits mais pas compilés.
- Import de la **vraie** sauvegarde (fichier absent du conteneur ; à tester sur le téléphone).
- Empreinte, notifications, FLAG_SECURE : code natif écrit, pas testé sur appareil.

## Prochaine action exacte
1. Ouvrir une session dans l'environnement cloud **« familiar »** (il autorise dl.google.com).
2. Installer JDK 17 + SDK Android (cmdline-tools, platform 36, build-tools), `flutter doctor`.
3. `cd appli-budget/app && tool/build_apks.sh` → corriger les erreurs Gradle éventuelles.
4. Vérifier `tool/privacy_check.sh` (aucune INTERNET dans offline).
5. Donner à Solar les 2 APK **et** `android/budget-release.jks` + `android/key.properties`
   (à garder hors Git, sinon impossible de mettre à jour l'appli).
