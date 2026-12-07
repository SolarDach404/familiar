# PROMPT FINAL : construis mon appli budget de A à Z, en autonomie

> Mode d'emploi : colle tout ce texte dans une session Claude Code ouverte sur le dépôt `solardach404/familiar`.

---

## 0. Ta mission et ton niveau d'autonomie
Construis, teste et livre mon application Android de gestion d'argent : **privée, sans pub, avec import de mes sauvegardes `.mmbackup`, création de catégories, et les thèmes de mon dashboard Familiar Perso**.

**Tu travailles seul, du début à la fin.**
- Ne me pose **pas** de questions pour des choix techniques ou visuels. Décide, puis note chaque décision et sa raison dans `appli-budget/app/DECISIONS.md`.
- Quand quelque chose casse (build, test, dépendance, réseau, Gradle, SDK…), **diagnostique et répare toi-même** : lis l'erreur, cherche la cause, corrige, relance. Change d'approche après 3 échecs sur la même piste.
- Ne t'arrête et ne me demandes que dans ces cas :
  - action irréversible ou publique (supprimer mes fichiers, publier quelque chose, pousser ailleurs que sur ta branche) ;
  - blocage impossible à contourner. Dans ce cas, dis exactement ce qui bloque et ce que je dois faire.
- Parle-moi en français simple : je ne suis pas développeur. Donne un point d'étape court à chaque phase terminée.

## 1. Utilise tous les outils utiles
- **Skills** : `superpowers:writing-plans` (plan écrit avant de coder), `superpowers:test-driven-development`, `superpowers:systematic-debugging` (à chaque bug), `superpowers:verification-before-completion` (avant d'annoncer qu'une étape est finie), `frontend-design:frontend-design` et `design:accessibility-review` (thème et écrans), `superpowers:requesting-code-review` en fin de projet.
- **Context7** (ou pub.dev) : vérifie la doc et la version stable de **chaque** librairie avant de t'en servir.
- **Sous-agents** : quand des tâches sont indépendantes, lance-les en parallèle (ex. thèmes pendant l'import), puis relis leur travail.
- **Playwright / Chromium** (déjà installé) : compile la version web Flutter (`flutter build web`), sers-la en local et fais des **captures de chaque écran dans chaque thème**. Regarde-les toi-même pour corriger le visuel.
- **Bash** : installe Flutter, le JDK et le SDK Android dans le conteneur. Les hôtes pub.dev, dl.google.com, Gradle et Maven sont joignables.
  - Si un hôte est bloqué, utilise les outils d'environnement (`get_environment` puis `update_environment`).
  - Une fois l'installation qui marche trouvée, propose de l'enregistrer comme **script de setup** de l'environnement, pour les prochaines sessions.
- **Git** : travaille sur la branche de la session. Fais un commit à chaque étape qui marche et pousse régulièrement. Pas de pull request sauf si je la demande.
- **SendUserFile** : envoie-moi l'APK, les captures d'écran et le rapport final.

## 2. Ce qui existe déjà dans le dépôt (à lire en premier)
- `appli-budget/PROMPT_COMPLET.md` : **le cahier des charges complet**. Tu le suis entièrement : confidentialité, stack, architecture, données, fonctions, import, sauvegardes, méthode.
  - Exception : sa section « 9. Mon thème » est **remplacée** par la section 4 ci-dessous.
  - Exception : là où il dit « attends ma validation », tu ne m'attends pas ; tu décides et tu documentes.
- `appli-budget/SPEC_IMPORT_MMBACKUP.md` : format exact de ma sauvegarde.
- `appli-budget/reference/` : lecteur Python de référence, fausse sauvegarde `fixtures/fake_v35.mmbackup`, tests. Lance `python3 -I -m unittest discover -s appli-budget/reference/tests` : ils doivent rester verts.
- `familiar-desktop-complete/familiar-perso/` : mon dashboard. Thèmes dans `src/style.css`, logique du thème perso dans `src/app.js`, fonds d'écran dans `src/wallpapers/`.

Le code de l'appli va dans `appli-budget/app/`.

**Ma vraie sauvegarde** : si `/root/.claude/uploads/d47cc6fd-6740-5f73-9bcd-db31429f321c/37a6f5e6-MoneyManager_20261207T005458.mmbackup` existe, teste l'import Dart avec elle en local. Résultat attendu :
- 3 comptes, 21 catégories, 156 opérations, 18 virements, 1 rappel ;
- soldes : Compte chèque 11,86 €, Livret 700,00 €, Cash 21,50 €.

Ne la copie **jamais** dans le dépôt et ne mets aucune de ses données dans un commit, un log ou une capture. Si le fichier n'existe plus, utilise la fausse sauvegarde et dis-moi à la fin de tester avec la vraie.

## 3. Catégories : je dois pouvoir les créer facilement
- Écran « Catégories » avec deux onglets, Dépenses et Revenus.
  - Créer, renommer, supprimer (avec choix de la catégorie qui récupère les opérations).
  - Fusionner deux catégories, archiver, réordonner par glisser-déposer.
- **Sous-catégories** sur un niveau : une catégorie peut contenir des sous-catégories.
- Pour chaque catégorie, au choix :
  - une **icône** dans une grille avec recherche (icônes Material, une centaine, classées par thème : maison, transport, nourriture, loisirs, santé, argent…) ;
  - une **couleur** dans une palette qui suit le thème, ou un sélecteur libre ;
  - un **budget mensuel** (optionnel).
- **Création à la volée** : dans l'ajout rapide d'une opération, un bouton « + Nouvelle catégorie » ouvre une petite fiche. Il crée la catégorie et la sélectionne sans quitter l'écran.
- Modèles prêts à l'emploi au premier lancement, sauf si j'importe d'abord ma sauvegarde.
- Tests : création, renommage, suppression avec réaffectation, fusion, sous-catégorie, et totaux des rapports qui incluent les sous-catégories.

## 4. Thèmes : reprendre ceux de mon dashboard Familiar Perso
Reprends **à l'identique** les thèmes de `familiar-desktop-complete/familiar-perso/src/style.css`, adaptés à Flutter.

Chaque thème a 8 couleurs :
- `bg` : fond ;
- `bg2` : surface ;
- `ink` : texte ;
- `mute` : texte secondaire ;
- `acc` : accent ;
- `w1`, `w2`, `w3` : les 3 lueurs du fond animé.

Le verre dépoli se calcule à partir de ces couleurs.

| Thème | Mode | bg | bg2 | ink | mute | acc | w1 | w2 | w3 |
|---|---|---|---|---|---|---|---|---|---|
| **Calm** (par défaut) | sombre | #0f0f0e | #1a1a18 | #f5f5f2 | #9b9b93 | #d83c30 | #2b1511 | #1b1b1a | #3a1a16 |
| Nuit | sombre | #0e1118 | #1a2030 | #e8ecf4 | #8590a6 | #5eead4 | #1f4e79 | #5b2a86 | #0f766e |
| Papier | clair | #efe9dc | #fbf8f1 | #26231e | #756e60 | #2848d8 | #f5c9a8 | #c9d7f2 | #e8dcb8 |
| Braise | sombre | #160b08 | #2a1510 | #f7e8dc | #b38b78 | #ff8a3d | #7a1f12 | #b4491a | #3b0f2a |
| TTY (police mono) | sombre | #020a04 | #06150a | #b7f5c4 | #4f8a5d | #39ff6a | #03240e | #064d1c | #021a09 |
| Océan | sombre | #06141f | #0d2a3d | #e6f4fb | #7fa6bd | #35c2d8 | #0b4a6b | #1a7a8c | #08243a |
| Forêt | sombre | #0a140d | #15281a | #e8f3e6 | #86a88a | #7bd36b | #1d5a2c | #3b7f3a | #0c2a16 |
| Rose | clair | #f6e9ee | #fff6f8 | #3a2530 | #8a6d79 | #d6336c | #f4b6c8 | #d9c2f2 | #f7d9c4 |
| Contraste (accessibilité) | sombre | #000000 | #101010 | #ffffff | #e0e0e0 | #ffe600 | #000000 | #000000 | #000000 |

Relis `style.css` pour vérifier ces valeurs avant de les recopier.

**Le style « Familiar » à reproduire :**
- Cartes en **verre dépoli** : surface `bg2` à environ 55–60 % d'opacité, flou d'arrière-plan (`BackdropFilter`, flou ≈ 18, saturation ≈ 1,3 ; Calm : flou 24, saturation 1,8).
- Bordure fine `ink` à 12 %, coins **très arrondis** (≈ 22 px pour les cartes, pilules pour les puces et les boutons), ombre douce.
- **Fond animé** : 3 lueurs floues (`w1`, `w2`, `w3`) qui dérivent lentement derrière le contenu.
  - Désactivé si « réduire les animations » est actif sur le téléphone, ou si le mode économie est activé.
- **Fonds d'écran** : `topographie.jpg` et `vagues-noires.jpg` (copiés depuis `src/wallpapers/` dans les assets), plus l'import de mes propres images (8 au maximum), avec un curseur « voile ».
  - Calm utilise un fond d'image intégré. **Aucune image ni police chargée depuis Internet.**
- Accent `acc` : boutons principaux, graphiques, sélection. Les couleurs des catégories dans les graphiques restent lisibles sur chaque thème : contraste vérifié, ajusté automatiquement au besoin.
- Police : celle du système, et monospace pour TTY.
- Chiffres en `tabular-nums` pour que les montants restent alignés.

**Éditeur de thème « Style »** (comme dans le dashboard) :
- 8 sélecteurs de couleur qui créent mon thème **« Perso »** ;
- **« Surprise me »** : même algorithme que `surprise()` dans `src/app.js` ;
- **Copier / coller un code de thème au format `FD-` + base64 du JSON des 8 couleurs**, dans l'ordre `bg, bg2, ink, mute, acc, w1, w2, w3`. Le format est **compatible avec mon dashboard** : un code copié dans l'un se colle dans l'autre ;
- **« Couleurs du fond »** : un thème tiré des teintes dominantes du fond d'écran ou d'une photo ;
- **Thème automatique selon l'heure** : plages horaires, thème de chaque plage, fondu ;
- bouton rapide « Thème suivant ».

**Architecture du thème :** tout est dans `lib/theme/`, avec un fichier de tokens par thème et une `ThemeExtension` pour le verre et les lueurs. **Aucune couleur en dur dans les écrans.** Une page « Galerie du thème » montre tous les composants.

**Vérification :**
- captures Playwright de l'accueil, des rapports, de l'ajout et des catégories, dans **les 9 thèmes** ;
- contrastes WCAG AA calculés automatiquement dans un test, pour `ink`/`bg`, `mute`/`bg2` et `acc`/`bg` ;
- un thème qui échoue est corrigé (et noté dans `DECISIONS.md`), sauf Contraste qui doit déjà passer.

## 5. Ordre de travail
1. Lis tout (section 2). Écris le plan dans `appli-budget/app/PLAN.md`, avec une case à cocher par étape.
2. Installe la chaîne de compilation (Flutter, JDK, SDK Android). Vérifie avec `flutter doctor` et un APK « hello world ». Note la recette d'installation qui marche.
3. Suis l'ordre des phases du cahier des charges. **Import `.mmbackup`, catégories et thèmes passent avant le reste.**
4. À chaque phase :
   - tests verts ;
   - `flutter analyze` propre ;
   - `tool/privacy_check.sh` vert ;
   - commit et push ;
   - case cochée dans `PLAN.md`.
5. Tiens à jour `appli-budget/app/POINT-DE-REPRISE.md` (même style que celui du dashboard) : ce qui est fait, vérifié, non vérifié, et la prochaine action exacte. Si la session s'arrête, une nouvelle session reprend à partir de ce fichier.

## 6. Définition de « terminé »
- [ ] APK release `offline` signé avec une clé locale. Le mot de passe et la clé ne sont **pas** dans Git : explique-moi où ils sont et comment les sauvegarder.
- [ ] APK release `online` signé de la même façon.
- [ ] Les deux APK sont envoyés avec SendUserFile.
- [ ] L'import de ma sauvegarde donne exactement les chiffres de la section 2, ou les tests sur la fausse sauvegarde sont verts et je suis prévenu de tester avec la vraie.
- [ ] Toutes les fonctions du cahier des charges sont faites, sinon la liste de ce qui manque et pourquoi.
- [ ] Les 9 thèmes et le thème Perso marchent. Un code `FD-` copié depuis mon dashboard donne bien les mêmes couleurs dans l'appli. Les captures me sont envoyées.
- [ ] Rapport de confidentialité : permissions, dépendances, appels réseau. Aucune permission `INTERNET` dans `offline`.
- [ ] Revue de code finale faite et corrections appliquées.
- [ ] `README.md` pour moi, en français simple : installer l'APK sur mon téléphone, importer ma sauvegarde, changer de thème, sauvegarder, et comment te demander une nouvelle fonction plus tard.
- [ ] Résumé final, honnête : ce qui marche, ce qui n'a pas pu être vérifié (ex. test sur un vrai téléphone), et les prochaines idées.
