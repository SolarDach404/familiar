# Familiar Perso — point de sauvegarde (21 novembre 2026, version 0.4.1 : profils, mode Bureau, choix de l'écran, assistant IA)

> **Mise à jour du 21 nov.** : voir `documentation/AI-CHECKPOINT.md` (état exact, prochaine action) et `documentation/TASKS.md`. Résumé : relecture complète du Rust (3 points fragiles corrigés, toujours jamais compilé), CSP et profil `release`, scripts v2 (`LANCER.bat` recompile tout seul si le code a changé, `METTRE-A-JOUR.bat` applique un zip de mise à jour avec sauvegarde), `LISEZ-MOI.md` remplace l'ancien `README.md` périmé.

## À coller pour reprendre une conversation
> Je reprends le projet « Familiar Perso » : une version personnelle, gratuite et locale d'un bureau Windows
> inspiré du Mac (inspiré de familiardesktop.com), en Tauri (Rust + HTML/CSS/JS). Je joins `familiar-perso.zip`
> (projet complet) et `POINT-DE-SAUVEGARDE.md` (état précis). Réponds en français, de façon simple
> (je ne suis pas développeur). Ce que je veux ensuite : ______.

---

## 1. Le projet
- **But** : recréer, pour un usage perso, gratuit et sécurisé, l'application Windows Familiar Desktop (bureau « Mac-like »), en privilégiant **l'esthétique et les widgets**.
- **Technologie** : Tauri 2 (Rust) + interface HTML/CSS/JS sans framework. Tout est local : aucun compte, aucune télémétrie.
- **Dossier de l'utilisateur** : `E:\Downloads\Familiar\familiar-perso` (extrait de `familiar-perso.zip`, qui crée un dossier `familiar-perso` à l'intérieur du dossier choisi). Ne pas lancer depuis le dossier `mise-a-jour` : il ne contient que quelques fichiers.
- **Utilisateur** : Solar, francophone, débutant côté développement. Aime les explications simples, étape par étape.

## 2. Fichiers livrés (dossier de sortie)
| Fichier | Contenu |
|---|---|
| `familiar-perso.zip` | Le projet complet, dernière version (sans les icônes générées). |
| `mise-a-jour.zip` | Seulement les fichiers modifiés (10), à copier PAR-DESSUS un projet existant. Inutile si on repart du zip complet. |
| `LISEZ-MOI.md` | Mode d'emploi complet (installation, utilisation, dépannage). |
| `POINT-DE-SAUVEGARDE.md` | Ce fichier. |
| `icone.png` | Icône 1024×1024 pour `npm run tauri icon`. |
| `familiar-apercu.html` | **Ancien** aperçu navigateur en un fichier : il ne contient pas l'Écran ni le bouton Style (à régénérer si besoin). |

## 3. Structure du code
```
INSTALLER.bat / LANCER.bat    scripts Windows (installation complète / lancement)
src/index.html                structure de l'interface
src/style.css                 thèmes (variables CSS) et styles
src/app.js                    widgets, thèmes, musique, centre de contrôle, style, icônes
src-tauri/src/main.rs         commandes : ai_chat, ai_models, list_monitors, set_desktop_mode, list_apps, launch_app, quit, media_control, open_service,
                              open_url, sys_status, set_volume, set_mute, set_radio, app_icons
src-tauri/src/ai.rs            assistant IA : requêtes vers Ollama / Gemini / compatible OpenAI (reqwest), liste des modèles
src-tauri/src/media.rs        session multimédia Windows + spectre audio (cpal + rustfft)
src-tauri/src/sysctl.rs       volume, Wi-Fi, Bluetooth, nom du réseau
src-tauri/src/icons.rs        icônes des raccourcis via un script PowerShell fixe
src-tauri/tauri.conf.json     fenêtre plein écran sans bordure + politique de sécurité (CSP)
src-tauri/capabilities/default.json   autorisation des événements (musique, spectre)
```
- CSP : `default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; frame-src https:`.
- Dépendances Rust : tauri 2, serde, serde_json, base64, cpal 0.15, rustfft 6, windows 0.58, reqwest 0.12 (json, rustls-tls).

## 4. Fonctionnalités faites
- **Barre du haut** : ◐ (menu Démarrer), Profil (nom du profil), Style, Contrôle, batterie, Modifier, Thème.
- **Profils** (nouveau) : thème, fond, ambiance, widgets, notes et Dock propres à chaque profil ; Nouveau / Dupliquer / Renommer / Supprimer. « Principal » (p1) garde les clés localStorage d'origine, les autres sont préfixées `pX:`. Les fonds (IndexedDB) sont partagés. Changer de profil = rechargement de la page.
- **Assistant IA** (nouveau) : programme « Visage » du Signal : clic sur le visage = fenêtre de discussion (le nom du programme, en bas à gauche, sert à passer au suivant) ; bouton « IA » dans la barre. Trois cerveaux au choix (réglages ⚙, propres au PC, communs aux profils) : Ollama (local, `http://127.0.0.1:11434`), Gemini (clé gratuite Google AI Studio, adresse fixe, modèles listés automatiquement), compatible OpenAI (LM Studio, Groq…). Menu « Mon PC » = conseil de taille de modèle ; lecture à voix haute (speechSynthesis, voix fr). Les requêtes passent par Rust (pas de souci CORS/CSP, clé hors de la page). Réponses non streamées, historique de 20 messages en mémoire. Interface testée avec un faux backend ; le Rust (`ai.rs`) n'a pas été compilé. Utilisateur : RTX 3090 24 Go + 16 Go de RAM → conseil Ollama + gros modèle (~30 milliards).
- **Choix de l'écran** : panneau Profil > « Écran d'affichage » liste les écrans branchés (commande Rust `list_monitors`) ; le choix (coin x,y de l'écran) est mémorisé pour ce PC, commun à tous les profils, et réappliqué à chaque démarrage. Testé avec de faux écrans côté interface ; le déplacement réel de la fenêtre n'a jamais été essayé.
- **Icônes des applications** : déjà en place (Dock et menu Démarrer), extraites des raccourcis du menu Démarrer par un script PowerShell fixe puis mises en cache (IndexedDB). Jamais vérifié dans l'app réelle ; sans icône, une pastille colorée avec l'initiale s'affiche.
- **Mode Bureau** (par défaut) : fenêtre maximisée, toujours derrière les autres, sans bouton dans la barre des tâches (commande Rust `set_desktop_mode`). Mode « Plein écran (devant) » = ancien comportement. Bouton « Quitter » dans le panneau.
- **Menu Démarrer** (Alt+Espace) : recherche des raccourcis du menu Démarrer Windows, clic droit pour épingler au Dock, ligne Musique (Spotify, YouTube Music).
- **Dock** avec les vraies icônes des applications (chargées en arrière-plan, mises en cache).
- **Widgets** (mode Modifier : glisser avec aimantation, redimensionner, supprimer, ajouter) :
  Signal (7 programmes : Onde, Pouls, Écho, Horloge, Visage, Torus, Ticker), Musique, Visualiseur (Barres, Orbite, Aura),
  **Écran** (colle un lien https : YouTube/Spotify convertis, ↗ ouvre dans le navigateur), Horloge, Calendrier, Terminal, Notes.
  Disposition par défaut : Signal, Musique, Horloge, Calendrier, Visualiseur.
- **Île dynamique** : heure ou morceau en cours ; au survol, commandes musique et minuteur (5/15/25 min).
- **Centre de contrôle** : Wi-Fi, Bluetooth, volume/sourdine, Clair/Sombre, raccourcis vers les réglages Windows.
- **Style** : 7 sélecteurs de couleurs, Surprise me, codes de thème (copier/coller), fonds d'écran perso (8 max, voile), thème tiré du fond d'écran.
- **Thèmes** : Nuit, Papier, Braise, TTY, et « perso ».
- **Musique** : lecture des infos Spotify / YouTube Music (via la session multimédia Windows, sans connexion) et ondes réactives au son réel du PC (analyse locale, rien d'enregistré). Animation simulée si la capture audio est impossible.
- Raccourcis : Alt+Espace (Démarrer), Échap (fermer), Ctrl+Alt+Q (quitter).

## 5. État de l'installation de l'utilisateur
- Problèmes rencontrés et résolus : PowerShell bloquait `npm` (solution : `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` ou `npm.cmd`) ; mauvais dossier (lancement depuis `mise-a-jour` au lieu du projet complet).
- Dernier point : l'utilisateur a re-extrait le projet complet dans `E:\Downloads\Familiar\familiar-perso` et doit double-cliquer sur `LANCER.bat`.
- `LANCER.bat` est maintenant autonome : il vérifie le dossier, lance `INSTALLER.bat` automatiquement si `node_modules` ou Rust manquent, et garde la fenêtre ouverte en cas d'erreur.
- **Pas encore confirmé** : installation de Rust et des outils C++ (20 à 40 min), création des icônes, première compilation, tout premier affichage de l'app. Le message d'erreur exact de la tentative « le lancer ne fonctionne pas » n'a pas été obtenu.
- Prochaine étape : si ça échoue, ouvrir `cmd` dans le dossier du projet, taper `npm.cmd run dev` et coller toute la sortie dans la conversation.

## 6. Ce qui n'est PAS vérifié
- Le code Rust n'a **jamais été compilé** (musique, volume, Wi-Fi/Bluetooth, icônes) : une petite correction est possible au premier build. Points les plus fragiles : appels de l'API Windows (`Activate`, `SetMute`, `DataReader`), icônes extraites depuis des raccourcis `.lnk`.
- Les scripts `INSTALLER.bat` et `LANCER.bat` n'ont pas été exécutés.
- Le rendu final n'a jamais été vu dans un navigateur ou dans l'app.
- YouTube peut refuser la lecture dans le widget Écran (le bouton ↗ sert de secours).
- L'analyse audio suit la sortie audio au démarrage : si l'utilisateur change de casque/enceinte, il faut relancer l'app.

- **Mode Bureau et choix de l'écran, à tester au premier lancement** : la fenêtre maximisée sans bordure peut recouvrir la barre des tâches (le Dock serait alors caché) ; le renvoi derrière les autres fenêtres au clic (événement Focused + `set_always_on_bottom`) et le retour après Win+D sont écrits mais jamais essayés.

- **Assistant IA** : reqwest est une nouvelle dépendance (compilation plus longue, erreur possible au premier build) ; les noms de modèles cités dans les conseils (llama3.2:3b, qwen2.5:7b/32b) sont indicatifs ; les limites de l'offre gratuite Gemini changent souvent (à vérifier chez Google) ; en gratuit, Google peut réutiliser les conversations.

## 7. Pas encore fait (idées)
- IA : micro (reconnaissance vocale locale), puis mot-clé d'appel (« Hey Familiar », désactivé par défaut avec voyant), réponses en continu, pouvoirs limités par liste fixe (lancer une appli du Dock, pause musique, minuteur, changer de profil)
- Thème TTY avec programmes (fetch, cava, life, orb, rain)
- Dock sur le côté + effet Genie (ouverture/fermeture des fenêtres)
- Aperçu des fenêtres ouvertes dans le Dock, pastilles micro et caméra
- Icônes d'applications posées directement sur le bureau (à confirmer si c'était voulu)
- Luminosité, éditeur d'écran de verrouillage, fonds animés / vidéo, changement de langue
- Widget Studio : widgets créés par code ou par une IA (vu sur les vidéos promo de Familiar)

## 8. Notes pour la suite
- Le dossier de travail est effacé entre les sessions : repartir du zip (`familiar-perso.zip`).
- Pour de petits changements, fournir un zip de mise à jour léger plutôt que tout le projet.
- Toujours faire un test de syntaxe JavaScript (`node --check src/app.js`) avant de livrer.
