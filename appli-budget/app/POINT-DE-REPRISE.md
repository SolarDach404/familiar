# Point de reprise

Dernière mise à jour : 2026-12-07.

## État
- Toutes les étapes 0 à 12 du `PLAN.md` sont faites : tests verts (`flutter test`), `flutter analyze` propre, `tool/privacy_check.sh` OK.
- APK release `offline` et `online` signés (clé locale `android/budget-release.jks` + `android/key.properties`, hors Git).
- Captures 9 thèmes × 4 écrans faites avec la démo web (données inventées).
- Revue de code finale faite, corrections appliquées (DECISIONS 23-25). Captures : `captures/` (`captures-*.jpg` = thème Briefing, `captures-familiar-*.jpg` = anciens thèmes).
- Thème Briefing ajouté et mis par défaut (DECISIONS 26).

## Reprendre
1. `tool/install_toolchain.sh` (Flutter 3.50.2, SDK Android 36/37, build-tools 36) si le conteneur est neuf.
2. Remettre `android/budget-release.jks` et `android/key.properties` (envoyés à l'utilisateur), sinon les APK sont signés en debug.
3. `flutter pub get && flutter analyze && flutter test`.
4. `flutter build apk --flavor offline --release && tool/privacy_check.sh`.

## Reste à faire / idées
- Tester l'import avec la **vraie** sauvegarde `.mmbackup` (absente de ce conteneur) : `REAL_MMBACKUP=/chemin flutter test test/import_legacy`.
- Import Excel direct (.xlsx), extraction complète des textes vers l'ARB.
