# Point de reprise

Mis à jour : 2026-12-28.
Branche : `claude/budget-solar-second-cerveau` (dépôt SolarDach404/familiar), partie de
`claude/appli-budget-briefing`. Version 1.3.0.

## Fait et vérifié
- Lien avec le second cerveau, virements visibles partout, relecture des bugs (voir DECISIONS.md).
- `flutter analyze` : aucune erreur ni avertissement. `flutter test` : tout est vert, dont chaque
  écran ouvert à la taille d'un téléphone (`test/screens_test.dart`).
- Vraie sauvegarde de Solar essayée hors du dépôt : tables identiques après restauration, soldes
  justes, et mêmes soldes calculés par le lecteur du site. Pour refaire :
  `REAL_BUDGETBACKUP=/chemin TZ=Europe/Paris flutter test test/v13_test.dart`.

## Compilation
- Par GitHub Actions, dans le dépôt privé du site (`budget.yml`), avec une clé d'essai ; la vraie
  signature se fait ensuite hors de GitHub. Ne jamais mettre la clé dans Git.

## Non vérifié sur un téléphone
- Installation, empreinte, notifications, widget et envoi réel vers le site.
