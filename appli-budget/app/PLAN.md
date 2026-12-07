# Plan

- [x] Lire PROMPT_FINAL / PROMPT_COMPLET / SPEC_IMPORT_MMBACKUP
- [x] Extraire le thème de Briefing.apk (THEME_BRIEFING.md)
- [x] Installer Flutter (3.50) dans le conteneur
- [ ] Installer JDK + SDK Android et compiler un APK : **bloqué** (dl.google.com refusé
      par le réseau de ce conteneur). À faire dans l'environnement cloud « familiar ».
- [x] Base de données drift chiffrée + migrations (schéma v1 exporté)
- [x] Lecteur .mmbackup en Dart, identique au lecteur Python (tests)
- [x] Import avec aperçu, renommage, choix des icônes, vérification des soldes
- [x] Catégories : créer, renommer, supprimer avec réaffectation, fusionner, archiver,
      réordonner, sous-catégories, icônes, couleurs, budget, création à la volée
- [x] Ajout rapide (calculatrice, catégories par usage, devise, prévue)
- [x] Opérations : liste, recherche, filtres, export CSV
- [x] Comptes, virements, devises et taux (manuels ; en ligne dans la version online)
- [x] Accueil (solde, donut, mois glissable), Rapports (comparaison, courbe, prévision)
- [x] Budgets avec alertes 80 % / 100 %
- [x] Récurrences et opérations prévues, rappels
- [x] Sauvegardes chiffrées, auto, restauration
- [x] Import CSV / Excel
- [x] Verrou PIN + empreinte, écran sécurisé
- [x] Thème : 5 styles × 7 accents + Perso, code BR-, auto jour/nuit, mode économie
- [x] Tests (93) + contraste de chaque thème
- [x] Démo web + captures Playwright
- [x] Config Android : variantes offline/online, permissions, signature hors Git
- [x] tool/privacy_check.sh (partie code vert ; partie APK à lancer après compilation)
- [ ] APK offline et online signés (voir POINT-DE-REPRISE.md)
- [ ] Test avec la vraie sauvegarde (sur le téléphone de Solar)
