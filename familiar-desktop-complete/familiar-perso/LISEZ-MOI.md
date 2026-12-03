# Familiar Perso — mode d'emploi

> **v0.6** : voir aussi `README.md` (assistant IA refait : détection automatique d'Ollama / LM Studio, réponses en direct, bouton Stop ; calendrier connectable ; F. Reserve supprimé ; nouvelles mimiques et séquenceur dans Signal/01).

Un bureau personnel pour Windows (et **Linux : voir `LISEZ-MOI-LINUX.md`**), inspiré du Mac : Dock, menu Démarrer, widgets, thèmes,
musique (Spotify, YouTube Music…), île dynamique et centre de contrôle.

**Gratuit, 100 % local** : aucun compte, aucune télémétrie, aucune requête réseau de l'application, sauf le widget Écran quand vous y collez un lien et le widget Marché (cours Binance).

---

## 0. Le plus simple : les deux scripts

1. Extrayez le zip (clic droit › Extraire tout).
2. Dans le dossier du projet, double-cliquez sur **INSTALLER.bat**.
   Il installe ce qui manque (Node.js, Rust, outils C++, WebView2) avec winget, installe le projet, crée les icônes et compile l'application. Comptez 20 à 40 minutes la première fois ; Windows peut demander une validation.
3. Ensuite, double-cliquez sur **LANCER.bat** pour démarrer Familiar Perso.

- `LANCER.bat` recompile tout seul si le code a changé depuis la dernière compilation ; `LANCER.bat dev` lance le mode développement.
- **`METTRE-A-JOUR.bat`** : placez un `mise-a-jour.zip` à côté (ou glissez-le sur le fichier) ; il sauvegarde `src` et `src-tauri\src` dans `sauvegardes\`, applique la mise à jour, recompile et relance.
- En cas d'échec, `INSTALLER.bat` indique l'étape fautive (Node, Rust, outils C++, WebView2, dépendances, icônes ou compilation).
- `INSTALLER.bat` peut être relancé sans risque : il saute ce qui est déjà installé. Relancez-le après une mise à jour pour recompiler.
- Si Windows affiche « Les outils viennent d'être installés… », fermez la fenêtre et relancez `INSTALLER.bat`.
- Si une erreur rouge apparaît, copiez-la pour qu'elle soit corrigée.

---

## 1. Essayer tout de suite (sans rien installer)

Ouvrez le fichier `src/index.html` dans Chrome ou Edge.
Les widgets, thèmes, l'île dynamique et le centre de contrôle fonctionnent avec des données d'exemple.
Ce qui ne marche **pas** dans ce mode : lancer de vraies applications, la vraie musique, le vrai volume et les radios Wi-Fi/Bluetooth.

---

## 2. Installer la vraie application (Windows 10/11, 64 bits)

### Prérequis (une seule fois)
1. **Node.js** (version LTS) : https://nodejs.org
2. **Rust** : https://rustup.rs
   Pendant l'installation, acceptez d'installer les **Outils de build C++** de Visual Studio.
3. **WebView2** : déjà présent sur Windows 11. Sur Windows 10 : https://developer.microsoft.com/microsoft-edge/webview2

Redémarrez le terminal après ces installations.

### Lancer
Dézippez le projet (par exemple dans `C:\familiar-perso`), ouvrez PowerShell dans ce dossier, puis :

```
npm install
npm run tauri icon chemin\vers\une-image.png
npm run dev
```

- `npm run tauri icon` crée les icônes : à faire **une seule fois**, avec une image PNG carrée (512×512 ou plus).
- La première compilation est longue (5 à 10 minutes). Les suivantes sont rapides.

### Créer l'installeur
```
npm run build
```
L'installeur apparaît dans `src-tauri\target\release\bundle\nsis`. Lancez-le pour installer Familiar Perso comme n'importe quel programme.

---

## 3. Utilisation

### Raccourcis
| Touche | Action |
|---|---|
| `Alt` + `Espace` | Ouvrir / fermer l'assistant IA (v0.6) |
| `Ctrl` + `Espace` | Ouvrir / fermer le menu Démarrer |
| `Entrée` (dans la recherche) | Lancer le premier résultat |
| `Échap` | Fermer le menu Démarrer et le centre de contrôle |
| `Ctrl` + `Alt` + `Q` | Quitter Familiar Perso (vos autres applications restent ouvertes) |
| `Alt` + `Tab` / touche Windows | Passer à une autre application |

### Menu Démarrer (bouton ◐ en haut à gauche)
- Tapez pour rechercher une application ; clic pour la lancer.
- **Clic droit** sur une application : l'épingler au Dock (ou l'en retirer).
- Ligne **Musique** : boutons Spotify et YouTube Music pour les ouvrir.

### Dock (en bas)
Vos applications épinglées. Clic pour lancer, clic droit pour désépingler.

### Widgets
Cliquez sur **Modifier** (en haut à droite) :
- **Glisser** un widget pour le déplacer (il s'aimante à la grille).
- **×** pour le supprimer.
- **Coin en bas à droite** (poignée visible en mode Modifier) : redimensionner le widget.
- La palette en bas permet d'en **ajouter** : Signal, Musique, Visualiseur, Écran, Horloge, Calendrier, Terminal, Notes.
- Cliquez sur **Terminé** pour verrouiller. La disposition est mémorisée.

| Widget | À savoir |
|---|---|
| **Signal** | Matrice de points. Un clic change de programme : Onde, Pouls, Écho, Horloge, Visage, Torus, Ticker. Réagit à la musique ; le Visage ouvre la bouche avec les basses ; le Ticker fait défiler le morceau en cours. |
| **Musique** | Pochette, titre, artiste, progression, précédent / lecture-pause / suivant. |
| **Visualiseur** | Un clic change de scène : Barres, Orbite, Aura. |
| **Horloge**, **Calendrier** | Analogique et mois en cours. |
| **Terminal** | Heure, batterie, cœurs du processeur, durée de session, thème. |
| **Notes** | Texte libre, enregistré automatiquement en local. |
| **Marché** | Cours réels Binance (sans compte ni clé), rafraîchis toutes les 30 s. Tapez une paire (BTCUSDT, SOLUSDT…), choisissez l’intervalle (1 min à 1 jour) et la vue : Courbe, Bougies, Liste (clic sur une ligne pour la suivre) ou Zen. Hors ligne : le widget l’indique. |
| **Signal/01** | Module matériel : œil dot-matrix (6 programmes : FACE, PULSE, RIPPLE, TORUS, CLOCK, TICKER, un clic sur l’œil change), cassette aux bobines animées par la musique, oscilloscope, séquenceur 16 pas (▶ PLAY, clic sur un pad). |
| **familiar-tty** | Terminal « riced » : boot simulé puis 5 espaces (touches 1 à 5 ou clic) : fetch, cava, life, orb, rain. |
| **Écran** | Un petit écran : collez un lien https et la page s'affiche (vidéo YouTube, titre ou playlist Spotify, site…). Survolez le widget pour modifier le lien. **↗** ouvre le lien dans le navigateur si un site refuse l'affichage en cadre. Redimensionnable. |

### Île dynamique (en haut, au centre)
Au repos : l'heure, ou le morceau en cours. **Survolez-la** pour ouvrir les commandes musique et le **minuteur** (5, 15 ou 25 minutes, avec un bip à la fin).

### Centre de contrôle (bouton « Contrôle »)
- **Wi-Fi** et **Bluetooth** : activer / désactiver (sans droits administrateur).
- **Son** : volume et sourdine du système.
- **Apparence** : Clair, Sombre ou autre thème.
- Raccourcis vers les réglages Windows Réseau, Son et Affichage.

### Style (bouton « Style » en haut à droite)
- **Couleurs du thème** : choisissez vous-même Fond, Surface, Texte, Accent et les 3 lueurs du fond animé. Le résultat devient votre thème « perso ».
- **Surprise me**, **Copier le code** et **Coller un code** : générer et partager un thème.
- **Fond d'écran** : ajoutez vos images (jusqu'à 8, réduites automatiquement et gardées en local). Cliquez sur une miniature pour l'appliquer ; **Supprimer** retire celle qui est active ; **Fond animé** revient au fond généré.
- **Voile** : assombrit le fond d'écran pour garder les widgets lisibles.
- **Couleurs du fond** : crée un thème à partir des teintes dominantes du fond d'écran actif.

### Profils et mode Bureau (bouton avec le nom du profil, en haut à droite)
- **Profils** : chaque profil a son propre thème, son fond d'écran, son ambiance (programme du Signal, scène du Visualiseur), ses widgets, ses notes et les applications de son Dock. Exemples : « Travail », « Détente », « Jeux ».
  - **Nouveau** : un profil vierge. **Dupliquer** : une copie du profil actuel, à modifier ensuite.
  - **Renommer** / **Supprimer** (le profil « Principal » ne peut pas être supprimé).
  - Changer de profil recharge l'écran en une seconde. Vos fonds d'écran ajoutés sont partagés : on les retrouve dans tous les profils.
  - Vos réglages actuels sont conservés : ils deviennent le profil « Principal ».
- **Bureau (derrière)** : Familiar reste derrière vos autres fenêtres, comme un vrai fond d'écran. Vos applications s'ouvrent par-dessus. Win+D (afficher le bureau) ramène Familiar à l'écran. Il n'a plus de bouton dans la barre des tâches.
- **Plein écran (devant)** : l'ancien comportement, par-dessus tout.
- **Écran d’affichage** : si vous avez plusieurs écrans, choisissez celui où Familiar s’affiche (Écran 1, Écran 2…). Le choix est retenu pour ce PC, commun à tous les profils.
- **Quitter Familiar Perso** : bouton en bas du panneau (utile car Ctrl+Alt+Q ne marche que si Familiar a le focus).

### Assistant IA
`Alt` + `Espace`, bouton **IA** de la barre ou de l'île. Ollama et LM Studio sont détectés automatiquement ; les clés OpenAI / Claude / Gemini / OpenRouter se collent dans ⚙. Réponses en direct, bouton Stop, historique, actions rapides. **Guide complet : `README.md` § 2.**

### Icônes des applications
Le Dock et le menu Démarrer affichent les vraies icônes de vos applications. Elles se chargent en arrière-plan après le lancement (quelques secondes la première fois) puis sont gardées en cache. En attendant, une lettre colorée s'affiche.

### Thèmes
- Bouton **Thème** : Nuit, Papier, Braise, TTY (puis votre thème perso s'il existe).
- Mode **Modifier** : **Surprise me** génère un thème aléatoire ; **Copier le code** / **Coller un code** pour partager un thème.

---

## 4. Musique : comment ça marche

- **Aucune connexion nécessaire.** L'application lit la session multimédia de Windows : l'appli Spotify, YouTube Music dans Chrome ou Edge, et la plupart des lecteurs apparaissent automatiquement.
- Lancez simplement la lecture dans votre lecteur habituel (ou via les boutons du menu Démarrer).
- Les **ondes bougent avec le son réel** du PC. L'analyse est locale : rien n'est enregistré et le micro n'est jamais utilisé.
- Si la capture audio est impossible, les ondes passent en animation simulée.
- Si vous changez de sortie audio (casque, enceinte), relancez Familiar Perso pour que l'analyse suive.

---

## 5. Confidentialité et sécurité

- Aucune requête réseau de l'application (politique CSP stricte), à une exception : le widget **Écran** charge uniquement le lien https que vous collez, dans un cadre isolé (`sandbox`). Les liens non https sont refusés. `netsh` lit aussi le nom du Wi-Fi.
- L'interface ne peut lancer que des raccourcis du menu Démarrer découverts par l'application, et une liste fixe de services (Spotify, YouTube Music, réglages Windows).
- Vos applications sont lancées par `explorer.exe`, sans shell. PowerShell sert uniquement à lire les icônes de vos raccourcis : script fixe, chemins transmis par l'entrée standard, et seulement pour des raccourcis du menu Démarrer.
- Vos préférences (thème, widgets, épingles, notes) restent sur votre PC.
- Pour tout réinitialiser, fermez l'application et supprimez le dossier `%LOCALAPPDATA%\local.familiar.perso`.

---

## 6. Dépannage

| Problème | Solution |
|---|---|
| `link.exe not found` à la compilation | Installez les « Outils de build C++ » de Visual Studio, puis relancez. |
| `icons/icon.ico` introuvable | Lancez `npm run tauri icon chemin\vers\une-image.png`. |
| Le menu Démarrer est vide ou incomplet | L'application liste les raccourcis du menu Démarrer. Certaines applications du Microsoft Store n'en ont pas. |
| Wi-Fi ou Bluetooth « Indisponible » | Pas d'adaptateur détecté, ou accès aux radios refusé : vérifiez Paramètres › Confidentialité. |
| Pas de pochette ou de morceau | Lancez la lecture dans le lecteur ; certains sites n'exposent pas leurs infos à Windows. |
| Les ondes semblent « fausses » | Sans capture audio réelle, elles sont simulées (voir partie 4). |
| Je suis bloqué en plein écran | `Ctrl` + `Alt` + `Q`, ou `Alt` + `F4`. |
| Erreur de compilation Rust | Copiez le message complet : c'est généralement une petite correction de version. |
| Une icône reste une lettre | Windows n'a pas fourni d'icône pour ce raccourci : ce n'est pas grave. |
| `INSTALLER.bat` dit que winget est introuvable | Installez « Programme d'installation d'application » depuis le Microsoft Store. |

---

## 7. Pour aller plus loin

```
src/index.html      structure de l'interface
src/style.css       thèmes (variables en haut du fichier) et styles
src/app.js          widgets, thèmes, musique, centre de contrôle
src-tauri/src/      code Rust : lancement d'apps, musique (media.rs), système (sysctl.rs)
```

- **Nouveau thème** : copiez un bloc `[data-theme="..."]` dans `style.css`, changez les couleurs, puis ajoutez son nom à la liste `THEMES` dans `app.js`.
- **Nouveau widget** : ajoutez une entrée dans l'objet `WIDGETS` de `app.js` (nom, taille en cases, fonction `mount`).

### Pas encore inclus
Aperçu des fenêtres ouvertes dans le Dock, pastilles micro et caméra, luminosité, éditeur d'écran de verrouillage, fonds animés, effet Genie, Dock sur le côté, thème TTY avec programmes, changement de langue.

---

### Thème « Calm » (look officiel)
Activé une fois au premier lancement (bouton Thème pour changer). Fond montagne chargé depuis Unsplash (seule image distante ; hors ligne, le fond reste uni #0f0f0e). Le Dock grossit sous le pointeur, l’île dynamique suit le son, les pastilles micro/caméra sont des indicateurs manuels (clic).
