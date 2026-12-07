# Appli budget : consignes pour Claude

- Lire d'abord POINT-DE-REPRISE.md, puis DECISIONS.md.
- Solar est francophone et débutant : réponses courtes, en français simple.
- Thèmes (lib/theme/) : famille Briefing + famille Familiar (9 thèmes du dashboard,
  copiés dans l'appli). Ne JAMAIS modifier le dashboard familiar-desktop-complete/ :
  tout le travail reste dans appli-budget/.
- Jamais de vraie sauvegarde ni de vraies données dans le dépôt, un log ou une capture.
- Jamais de clé de signature ni de mot de passe dans Git.
- Version offline : aucune permission INTERNET. Aucune dépendance de pub ou de pistage.
- Flutter : `export PATH=/opt/flutter/bin:$PATH`. Après un changement de tables :
  `dart run build_runner build` puis `dart run drift_dev make-migrations`.
- Noter chaque nouveau choix dans DECISIONS.md et tenir POINT-DE-REPRISE.md à jour.
