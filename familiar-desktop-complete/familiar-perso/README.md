# Familiar Perso (Familiar Desktop) — v0.12.0

Un bureau personnel, gratuit et **100 % local**, inspiré de [familiardesktop.com](https://familiardesktop.com) : « calm by design », verre dépoli, Dock à loupe, Dynamic Island audio-réactive, widgets, thèmes, assistant IA.
Application **Tauri 2** (Rust) + interface **HTML / CSS / JS sans framework**. Aucun compte, aucune télémétrie.

> Le mode d'emploi détaillé (installation Windows, dépannage, profils…) reste dans `LISEZ-MOI.md` ; Linux : `LISEZ-MOI-LINUX.md`.

---

## 1. Architecture et lancement rapide

```
src/                    interface (rien à compiler)
  index.html            structure : barre du haut, île, Dock, panneaux, fenêtre IA
  style.css             thèmes (variables CSS), verre dépoli, composants
  app.js                widgets de base, thèmes, fonds d'écran, Dock, centre de contrôle, assistant IA
  errlog.js / diag.js   journal d'erreurs, diagnostic, réparation, notifications récentes
  widgets5.js           Anniversaires, Minuteurs, Kanban, Courses, Traducteur
  more3.js              conversations IA multiples, mode zen, dates, heure d'une ville, hasard
  widgets4.js           Post-it, Carnet, Calculatrice, Jauges du temps, Soleil & Lune, Cadre photo
  more2.js              rappels d'événements, commandes perso, snippets
  widgets3.js           Chrono, Rebours, Habitudes, Humeur, Pensée, Fuseaux, Respiration, Mot de passe, Snake
  plus.js / more.js     extras de la palette (conversions, ambiances, pause, économie, mémoire IA, aide…)
  widgets2.js           Tâches, Météo 7 jours, Moniteur, Actualités RSS, Presse-papiers, Briefing, Studio, Signal/02
  features.js           palette Ctrl+K, Focus, thème/profil auto, veille, voix, personnalités et pouvoirs de l'IA
  modules.js            Signal/01 (visage, cassette, oscilloscope, séquenceur), Calendrier, familiar-tty
  extras.js             thème Calm, loupe du Dock, île audio-réactive, pastilles micro/caméra, météo, horloge
  wallpapers/           fonds d'écran intégrés
src-tauri/              application native (Rust)
  tauri.conf.json       fenêtre maximisée sans bordure, sécurité (CSP)
  src/main.rs           commandes (apps, volume, Wi-Fi, mode Bureau…)
  src/ai.rs             IA côté Rust (secours sans CORS) + téléchargement des calendriers .ics
  src/media.rs, sysctl.rs, privacy.rs, apps.rs, icons.rs, running.rs
INSTALLER.bat / .sh     installation complète + compilation
LANCER.bat / .sh        démarrage (recompile si le code a changé)
_checkpoints/           (dans le dépôt de travail uniquement) sauvegardes intermédiaires
```

### Option A — Application complète (Windows / Linux)
- **Windows** : double-clic sur `INSTALLER.bat` (première fois, 20 à 40 min), puis `LANCER.bat`.
- **Linux** : `./INSTALLER.sh` puis `./LANCER.sh` (voir `LISEZ-MOI-LINUX.md`).
- À la main : `npm install` puis `npm run dev` (développement) ou `npm run build` (installeur).
- La fenêtre démarre **maximisée, sans bordure** ; en mode « Bureau » elle reste derrière vos autres fenêtres.

### Option B — Aperçu dans le navigateur (sans compiler)
```bash
cd src
python -m http.server 8765        # ou : npx serve .
```
Ouvrez <http://localhost:8765>. Le plein écran s'active au premier clic. Dans ce mode, le système (volume, Wi-Fi, vraies icônes, micro/caméra) est simulé ; l'IA, la météo, le Marché, le calendrier (import de fichier) fonctionnent.

---

## 2. Connecter une IA (pas à pas)

Ouvrez l'assistant avec **`Alt + Espace`** (ou `Ctrl + Alt + A`), le bouton **IA** en haut, le bouton **IA** de la Dynamic Island, ou le point « IA » du widget Signal/01.

**Dès que Ollama ou LM Studio tourne sur votre PC, Familiar le détecte tout seul** (ports 11434 et 1234), choisit un modèle et affiche « ● connecté ». Rien à configurer.

### Option 1 — Locale, gratuite, privée (recommandée) : Ollama

**Windows**
1. Téléchargez et installez Ollama : <https://ollama.com/download>.
2. Ouvrez un terminal (`cmd` ou PowerShell) et téléchargez un modèle :
   ```
   ollama run qwen2.5-coder:7b
   ```
   (ou `ollama run llama3.2` pour un modèle généraliste léger ; tapez `/bye` pour quitter la discussion, le modèle reste installé).
3. Laissez Ollama ouvert (icône près de l'horloge), puis `Alt + Espace` dans Familiar : le modèle apparaît dans la liste déroulante.

**Linux**
```bash
curl -fsSL https://ollama.com/install.sh | sh
ollama run llama3.2          # ou qwen2.5-coder:7b
```
Le service démarre seul (`systemctl status ollama`).

**Quel modèle ?** 8 Go de RAM sans carte graphique : `llama3.2:3b` ; 16 Go : `qwen2.5:7b` ou `qwen2.5-coder:7b` ; carte graphique 24 Go : un modèle de ~30 milliards.

**Streaming et CORS (si nécessaire).** Dans l'application Windows, la page a pour origine `http://tauri.localhost`, que Ollama n'autorise pas par défaut. Sans réglage, Familiar bascule automatiquement sur un mode de secours **sans affichage progressif** (la réponse arrive d'un bloc). Pour retrouver le flux en temps réel :
- Windows (PowerShell), puis quittez et relancez Ollama :
  ```
  setx OLLAMA_ORIGINS "*"
  ```
- Linux : `sudo systemctl edit ollama`, ajoutez `Environment="OLLAMA_ORIGINS=*"`, puis `sudo systemctl restart ollama`.

Dans un navigateur (Option B), `localhost` est déjà autorisé.

### Option 2 — LM Studio ou API en ligne

- **LM Studio** : installez-le (<https://lmstudio.ai>), téléchargez un modèle, onglet *Developer* → **Start Server** (port 1234). Activez « Enable CORS » pour le flux dans un navigateur. Familiar le détecte seul.
- **Clés API** : ⚙ → *Service* → OpenAI, Claude (Anthropic), Gemini (clé gratuite sur Google AI Studio) ou OpenRouter → collez la clé → la liste des modèles se remplit → choisissez. La clé est enregistrée **uniquement sur ce PC** (stockage local de l'application) et n'est envoyée qu'au service choisi. Les services en ligne facturent selon leur offre ; en offre gratuite, certains peuvent réutiliser vos conversations.

### Utilisation au quotidien
- **Réponses en direct**, bouton **Stop** (le texte déjà reçu est conservé), `Entrée` envoie, `Maj + Entrée` saute une ligne.
- **Actions rapides** : Résumer, Corriger, Traduire, Expliquer (sur le texte saisi, sinon sur le presse-papiers), Idées.
- **Historique** conservé d'une session à l'autre (🗑 = nouvelle conversation) ; ⧉ copie une réponse ; 🔈 lit à voix haute.
- **Voyant d'état** (bouton IA, fenêtre, widget Signal/01) : vert = connecté, accent pulsant = génération, rouge = hors ligne. Le visage réagit : concentré pendant la génération, rieur après une réponse, surpris en cas d'erreur.
- Délais : 30 s (en ligne) / 90 s (local, le temps de charger le modèle) avant la première réponse, puis 60 s sans nouvelles ; les erreurs sont expliquées en clair sans bloquer l'interface.

---

## 3. Raccourcis, thèmes, fonds d'écran, calendrier

| Raccourci | Action |
|---|---|
| `Alt + Espace` (ou `Ctrl + Alt + A`) | Ouvrir / fermer l'assistant IA |
| `Ctrl + K` | Palette de commandes : applis, thèmes, profils, minuteurs, calcul (`12*(3+4)`), `tâche …`, `note …`, sinon question à l'IA |
| `Ctrl + L` | Écran de veille décoratif (horloge, date, météo) — pas un verrou de sécurité |
| `Ctrl + Espace` | Ouvrir / fermer le menu Démarrer |
| `Win + D` | Afficher le bureau (mode Bureau : ramène Familiar au premier plan) |
| `Ctrl + Alt + Q` | Quitter Familiar |
| `Échap` | Fermer l'IA, Démarrer, Style, Contrôle, Profils |
| `1` à `6` | Sur **Signal/01** (pointeur dessus) : change de programme (Visage, Pulse, Onde, Tore, Horloge, Défilant) |
| `1` à `6` | Sur **familiar-tty** (hors onglet `sh`) : espace de travail fetch, cava, life, orb, rain… (`ws <1-6>` dans `sh`) |

**Signal/01** : le visage cligne de façon irrégulière, regarde autour de lui ou suit le curseur, plisse les yeux pendant une génération IA ou un pic audio, fait un clin d'œil au clic, devient rieur au survol, sursaute (en rouge `#d83c30`) lors d'une alerte (fin de minuteur, erreur IA, micro/caméra qui s'allume) et s'endort après 2 minutes d'inactivité. Onglets **PAD** (12 raccourcis) / **SÉQ 16** (séquenceur 16 pas : caisse, claire, charleston, tempo réglable).

**Thèmes** : *Calm* (par défaut), Nuit, Papier, Braise, TTY, + couleurs personnalisées (bouton **Style** : « Surprise me », copier / coller un code). Bouton **Thème** pour passer au suivant.

**Fonds d'écran** (Style) : vignettes cliquables, **+ Importer une image**, ou **glisser-déposer** une image sur le bureau ; l'image est gardée (IndexedDB). Curseur *Voile*, bouton *Fond animé*. Les messages (ex. « Pas de place ») sont des bulles qui disparaissent seules en 2 à 3 s.

**Calendrier** (widget) : `‹ ›` change de mois, un clic sur un jour affiche / crée des événements, `＋` ajoute pour aujourd'hui, `⚙` connecte des calendriers :
- **Google Agenda** : paramètres de l'agenda → *Intégrer l'agenda* → copiez l'**adresse secrète au format iCal** (`…/basic.ics`) → collez-la dans ⚙ → *Connecter*. Lecture seule, actualisée toutes les 30 min ; ne partagez pas cette adresse.
- **Flux .ics** (Outlook, Nextcloud, Apple…) : même principe, ou **Importer un fichier .ics**.
- Répétitions prises en charge : quotidienne, hebdomadaire, mensuelle, annuelle (intervalle, COUNT, UNTIL). Les événements créés dans le widget restent sur ce PC.

## 3 bis. Nouveautés v0.7
- **Focus / Pomodoro** : bouton *Focus* de l'île (ou palette) : 25 min de travail (bureau atténué, visage concentré), pause 5 min (15 après 4 séances), séances comptées par jour.
- **Thème et profil automatiques** (panneau *Style*, tout en bas) : plages horaires, thème ou profil de chaque plage, durée du fondu, bouton « Appliquer maintenant ».
- **Parler à Familiar (🎤)** : la parole est réécrite dans la zone de texte, puis envoyée si « Envoyer dès que j'ai fini » est coché. Trois niveaux, choisis automatiquement :
  1. moteur vocal de la fenêtre (marche dans un navigateur Chrome/Edge, **pas dans la fenêtre Windows de l'appli**, qui n'en a pas) ;
  2. sinon, **enregistrement + transcription Whisper** : avec votre clé OpenAI (⚙ → OpenAI) ou un serveur Whisper local compatible OpenAI (champ « Serveur Whisper local », ex. `http://localhost:8080/v1`) ; l'enregistrement s'arrête tout seul après 1,5 s de silence ; l'audio part chez OpenAI si vous utilisez sa clé ;
  3. sinon, la dictée de Windows : cliquez dans la zone de texte et appuyez sur **Win + H**.
  L'option « Hé Familiar » (micro toujours actif, désactivée par défaut) n'existe que si le niveau 1 fonctionne.
- **IA** : **personnalités** (Concis, Prof de code, Relecteur, Coach) dans ⚙ ; **actions sur le bureau** (thème, minuteur, événement, tâche, note, focus) que l'IA *propose* sous forme de boutons : rien ne s'exécute sans votre clic.
- **Widgets** : Tâches (échéances visibles dans le Calendrier), Météo 7 jours + pluie des 6 h, Moniteur en points, Actualités (RSS/Atom, jusqu'à 4 flux), Presse-papiers (R = résumer, T = traduire via l'IA), Briefing du jour, Studio (compteurs et liens perso), Signal/02 (spectre, horloge binaire, jeu de la vie ; touches `1`–`3`).
- **Signal/01** : séquenceur à 4 motifs A–D + motif aléatoire ↻ ; le visage (maintenant simple : deux yeux ronds et un petit sourire, quelques humeurs douces) s'attriste si la batterie est faible et se réjouit quand le Marché monte.
- **v0.8 — dans la palette `Ctrl + K`** : conversions (`20 km en miles`, `70 f en c`, `5 lb en kg`), recherche Web (`g chats mignons`), historique du presse-papiers (`clip`), **ambiances sonores** générées sur place (`ambiance` : pluie, vagues, bruit brun ou blanc, avec option « automatique pendant le Focus »), **rappel de pause** (30 / 45 / 60 min), **mode économie** (coupe le flou ; automatique sous 20 % de batterie), **export / import des réglages** (fichier JSON ; clés API, historique IA et presse-papiers exclus). Nouveau widget **Séances** : barres des 7 derniers jours et série de jours consécutifs.
- **v0.9 — 9 widgets** : Chronomètre à tours, Compte à rebours (J-n), Habitudes (7 jours + série), Humeur du jour (14 jours), Pensée du jour (dictons anciens + vos citations), Heures du monde, Respiration guidée (carrée 4-4-4-4 ou 4-7-8), Mots de passe (générés ici, jamais envoyés ; copie effacée du presse-papiers après 30 s), Snake (flèches, pointeur sur le widget).
- **v0.9 — palette `Ctrl + K`** (ou double-clic sur le bureau) : « Ajouter le widget : … » pour tous les widgets, **Aide : raccourcis clavier**, thèmes **Océan, Forêt, Rose**, **teinte chaude** (douce / forte / auto dès 21 h), **zoom** de l'interface (90–125 %), **animations réduites**, **veille automatique** (5 / 10 / 30 min), confettis à la fin d'une séance de Focus, **mémoire de l'IA** (`retiens je m'appelle Léo`, voir / oublier), puces IA « Plus court », « Mail pro », « Expliquer le code », « Pour/contre », **export de la conversation IA** (Markdown), **sauvegarde automatique quotidienne** des réglages avec bouton de restauration.
- **v0.10 — 6 widgets** : **Post-it** (4 couleurs, autant que voulu), **Carnet** (plusieurs notes + recherche), **Calculatrice**, **Jauges** (jour / semaine / mois / année en points), **Soleil & Lune** (lever, coucher, durée du jour pour la ville de la météo ; phase de la Lune), **Cadre photo** (vos images, réduites à 1280 px et gardées sur ce PC ; diaporama toutes les 12 s).
- **v0.10 — palette** : **rappels d'événements** (5 / 10 / 30 min avant, pour le calendrier local et les flux .ics ; tâches du jour rappelées à 9 h), **commandes perso** (`commande Mon site = https://…` ou `= app:Nom`), **snippets** (`snip signature = Cordialement, …`, puis « Snippet : signature » copie le texte).
- **v0.11 — 5 widgets** : **Anniversaires** (âge à venir, rappel le jour J), **Minuteurs** multiples nommés (message + bip à la fin), **Kanban** (À faire / En cours / Fait : clic = avancer, clic droit = supprimer), **Courses**, **Traducteur** (via votre IA).
- **v0.11 — palette et IA** : **conversations IA multiples** (sélecteur dans l'assistant, titre automatique, 12 maximum), **mode zen** (`Ctrl + Maj + Z` : masque tous les widgets), calculs de dates (`dans 3 semaines`, `j-2027-01-10`), **heure dans une ville** (`heure tokyo`), tirages (`choisis pizza, sushi ou burger`, pile ou face, dé).
- **Correctif** : les boutons ✕ (calendrier, tâches, presse-papiers R/T, rebours, habitudes, fuseaux, Studio…) étaient invisibles dans les versions 0.7 à 0.10 (conflit de style avec la croix de suppression des widgets) ; ils s'affichent maintenant.
- **v0.12 — fiabilité** : les calculs (widget Calculatrice et palette) n'utilisent plus `eval`, que la politique de sécurité de l'appli interdit (ils auraient échoué dans la vraie fenêtre) ; un widget qui plante n'arrête plus les autres (il est mis de côté après 30 erreurs, un message l'indique) ; **journal d'erreurs** (30 dernières) ; palette `Ctrl + K` → **Diagnostic** (rapport à copier-coller en cas de problème : version, widgets, état de l'IA, erreurs récentes ; ni clés API ni conversations), **Notifications récentes**, **Réparer le bureau**, **Vider le bureau**, **Nouveautés** ; thème **Contraste** (noir, blanc, jaune) ; les **commandes récentes** remontent en tête de la palette ; astuces de bienvenue au premier lancement.
- **Vérifié sous la vraie CSP** : toute la suite de tests automatiques a été rejouée avec exactement la politique de sécurité de `tauri.conf.json` (aucune violation).
- **Limites** : le Moniteur affiche FPS, mémoire JS, batterie et réseau (pas le CPU/RAM du système : cela demande du Rust) ; le Dock affiche les titres des fenêtres ouvertes au survol, sans miniatures ; pas d'effet Genie ; le presse-papiers n'est lu que lorsque la fenêtre a le focus.

**Widgets** : Marché (cours Binance, 4 vues), Signal/01, familiar-tty, Musique (bouton – pour réduire), Visualiseur, Écran, Horloge, Calendrier, Terminal, Notes.

---

## 4. Confidentialité
Aucune télémétrie. Connexions réseau : Binance (Marché), Open-Meteo (météo), le service IA que **vous** choisissez, les adresses de calendrier que **vous** ajoutez, et les liens collés dans le widget Écran.
