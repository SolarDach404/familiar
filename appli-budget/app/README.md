# Mon budget — appli Android privée

Une appli pour suivre ton argent, qui **reste sur ton téléphone** : pas de compte, pas de pub, pas de traceur, base chiffrée.

Il existe deux versions (même appli, mêmes écrans) :

| Version | Internet | Pour qui |
|---|---|---|
| **offline** (conseillée) | Aucune permission Internet. Rien ne peut sortir du téléphone. | Tout le monde. |
| **online** | Deux usages, éteints par défaut : les taux de change de la Banque centrale européenne (*Plus → Devises*, seuls des codes de devises partent) et l'envoi automatique vers ton site « second cerveau » (*Plus → Relier au second cerveau*). | Si tu veux voir tes comptes en direct sur ton site, ou si tu as plusieurs devises. |

Les deux versions ont le même identifiant : tu peux passer de l'une à l'autre sans perdre tes données (installe simplement l'autre APK par-dessus). Tu ne peux pas avoir les deux en même temps.

---

## 1. Installer l'APK

1. Copie le fichier `app-offline-release.apk` sur ton téléphone (câble USB, Google Drive, e-mail à toi-même…).
2. Ouvre-le depuis l'appli *Fichiers* du téléphone.
3. Android demande d'autoriser l'installation depuis cette source : accepte (*Paramètres → Installer des applis inconnues*), puis *Installer*.
4. Play Protect peut afficher « appli inconnue » : c'est normal pour une appli qui ne vient pas du Play Store. Choisis *Installer quand même*.

**Mise à jour** : installe le nouvel APK par-dessus. Tes données restent, **à condition que l'APK soit signé avec la même clé** (voir § 6).

## 2. Importer ta sauvegarde de l'ancienne appli (« Gestion budget – dépenses »)

1. Dans l'ancienne appli : fais une sauvegarde. Tu obtiens un fichier `MoneyManager_….mmbackup`.
2. Au **premier lancement** de Mon budget, choisis *Ancienne appli (.mmbackup)* (ou plus tard : *Plus → Importer mon ancienne appli*).
3. Choisis le fichier. L'appli le lit **sans le modifier** et n'en lit jamais ton e-mail ni tes jetons de synchronisation.
4. Vérifie l'aperçu :
   - les nombres de comptes, catégories, opérations, virements ;
   - **les soldes** : chaque compte doit avoir une coche verte. S'il y a un écart, l'import est bloqué ; tu peux cocher « Importer quand même » si tu connais la raison ;
   - les noms des catégories : tu peux les corriger avant d'importer.
5. *Importer (tout ou rien)* : soit tout est importé, soit rien n'est modifié.

Tu peux réimporter plus tard une sauvegarde plus récente : rien ne sera en double, seules les nouveautés sont ajoutées et tes modifications faites dans Mon budget sont gardées (attention : une opération que tu as supprimée ici reviendrait).

**Important** : l'import a été testé avec une fausse sauvegarde construite d'après la structure de l'ancienne appli. Vérifie les chiffres avec ta vraie sauvegarde (attendu : 3 comptes, 21 catégories, 156 opérations, 18 virements ; soldes 11,86 € / 700,00 € / 21,50 €).

**Fichier CSV** (banque, tableur) : *Plus → Importer un fichier CSV*. Les colonnes sont devinées, tu les corriges, tu vois l'aperçu, puis tu importes. Depuis Excel : *Enregistrer sous → CSV*.

## 3. Utiliser l'appli au quotidien

- **Ajouter une dépense** : gros bouton **+** → tape le montant (calculatrice : `12,50+3`) → touche une catégorie. C'est enregistré.
- **Revenu, autre compte, autre date, note** : sur le même écran, avant de choisir la catégorie.
- **Virement entre comptes** : icône ⇄ en haut.
- **Périodes** : glisse la barre de période à gauche/droite (mois futurs compris). Le début du mois peut être ton jour de paie (*Plus → Début du mois*).
- **Paiements récurrents** (loyer, abonnements, salaire) : *Plus → Paiements récurrents*. « Automatique » les ajoute tout seul ; « Rappel à confirmer » crée une opération prévue et t'envoie une notification, puis tu fais *Marquer payée*.
- **Budgets** : *Plus → Budgets*. Alerte à 80 % puis à 100 % du mois.
- **Verrouillage** : *Plus → Verrouillage et confidentialité* : code (4 à 8 chiffres, puis ✓) + empreinte, délai, et blocage des captures d'écran (activé par défaut). Après 5 codes faux, l'appli impose une attente qui grandit.

## 4. Changer de thème

Par défaut, l'appli a le look de ton appli **Briefing** : fond sombre avec des lueurs (« aurora »), cartes en verre avec un liseré lumineux, accent Champagne.

- **Thème Briefing** : *Plus → Éditeur de style* :
  - 7 accents : Champagne, Néon, Émeraude, Braise, Océan, Améthyste, Argent ;
  - 5 styles : Nocturne (par défaut), Plasma (lueurs fortes), Verre liquide, Neumorphisme (ombres douces), Porcelaine (clair).
- **Vite** : l'icône palette en haut passe au thème suivant (les 7 Briefing, puis les 9 Familiar).
- **Galerie** : *Plus → Galerie de thèmes* — tous les éléments dans le thème choisi. Les 9 thèmes du dashboard Familiar Perso (Calm, Nuit, Papier, Braise, TTY, Océan, Forêt, Rose, Contraste) restent disponibles.
- **Éditeur de style** : *Plus → Éditeur de style* :
  - 8 couleurs à choisir, ou *Surprise me* ;
  - **code FD-** : copie le code de ton dashboard et colle-le ici (et inversement) pour avoir les mêmes couleurs ;
  - couleurs tirées de ton fond d'écran ou d'une photo ;
  - fond d'écran (2 intégrés + jusqu'à 8 à toi) et voile ;
  - thème selon l'heure (ex. Papier le jour, Nuit le soir) ;
  - mode économie (coupe les lueurs animées ; elles sont aussi coupées si Android demande de réduire les animations).

## 5. Sauvegarder

*Plus → Sauvegardes et export* :

- **Sauvegarde protégée par mot de passe** (conseillée) : un fichier `.budgetbackup` chiffré (AES-256). Range-le où tu veux (cloud, clé USB). **Sans le mot de passe, personne ne peut la rouvrir — toi non plus.**
- **Sauvegarde automatique** : chaque jour ou chaque semaine (les 7 dernières par défaut), chiffrée avec une clé de ce téléphone, dans l'espace privé de l'appli. Elle protège des erreurs, **pas de la perte ou du vol du téléphone** : de temps en temps, fais aussi une sauvegarde protégée par mot de passe et range-la ailleurs.
- **Restaurer** : aperçu du contenu, puis remplacement. Une sauvegarde de sécurité est faite juste avant.
- **Exporter** tes opérations en Excel (.xlsx) ou CSV.

Les sauvegardes Android/Google sont désactivées pour cette appli (la base ne part jamais dans le cloud sans toi).

## 6. La clé de signature (à garder précieusement)

Les APK sont signés avec **ta** clé : `android/budget-release.jks` et son mot de passe dans `android/key.properties`. Ces deux fichiers **ne sont pas dans Git** (exprès). Je te les ai envoyés avec les APK.

- Garde-les dans un endroit sûr (gestionnaire de mots de passe, clé USB chiffrée).
- Sans eux, une future version ne pourra pas s'installer par-dessus : il faudrait désinstaller l'appli, donc restaurer une sauvegarde.
- Pour recompiler : remets-les dans `appli-budget/app/android/`.

## 7. Demander une nouvelle fonction à Claude

Ouvre une session Claude Code sur ce dépôt et écris par exemple :

> Dans `appli-budget/app`, lis `CLAUDE.md`, puis ajoute [ta demande, ex. « un graphique des dépenses par jour de la semaine dans Rapports »]. Garde les tests verts et `tool/privacy_check.sh` vert. Donne-moi l'APK offline signé à la fin (la clé est dans `android/`, je la remets).

Conseils : décris ce que tu veux voir à l'écran, pas comment le coder. Une demande par session, c'est plus sûr. Rappelle que la version offline ne doit jamais avoir Internet.

## Pour les curieux

- `CLAUDE.md` : conventions et commandes (pour Claude ou un développeur).
- `ARCHITECTURE.md` : organisation du code et de la base.
- `DECISIONS.md` : les choix faits pendant la construction, et pourquoi.
- `RAPPORT-CONFIDENTIALITE.md` : ce que l'appli fait (et ne fait pas) avec tes données.
