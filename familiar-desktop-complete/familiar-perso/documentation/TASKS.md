# Familiar Perso — tâches

## Fait
- [x] Interface : widgets (Signal, Musique, Visualiseur, Écran, Horloge, Calendrier, Terminal, Notes), thèmes, Style, île dynamique, centre de contrôle
- [x] Profils, mode Bureau, choix de l'écran, assistant IA (Ollama / Gemini / compatible OpenAI)
- [x] Vérification croisée : 68 identifiants HTML, 15 commandes Rust, 2 événements (media, spectrum), syntaxe `app.js`
- [x] Relecture du Rust : 3 points fragiles corrigés (nom d'écran, taille de flux, encodage des icônes)
- [x] CSP : `connect-src ipc:` ajouté ; profil `release` allégé ; version 0.4.1
- [x] Scripts v2 : INSTALLER.bat, LANCER.bat (recompile si le code est plus récent), METTRE-A-JOUR.bat
- [x] LISEZ-MOI.md à jour (l'ancien README.md ne décrivait ni profils, ni Bureau, ni IA)

- [x] Portage Linux écrit (apps .desktop, MPRIS/playerctl, parec, wpctl/pactl, nmcli, bluetoothctl, icônes de thèmes, scripts .sh) : **jamais compilé**

- [x] Widget Marché (cours Binance, 4 vues : Courbe, Bougies, Liste, Zen) ; paquet .rpm automatique sous Fedora (v0.5.0) — jamais compilé

- [x] Fonds d'écran : 2 fonds intégrés (`src/wallpapers/`), galerie cliquable, bouton « + Importer une image », glisser-déposer (`dragDropEnabled: false`), persistance IndexedDB — jamais lancé

- [x] v0.5.2 : fonds d'écran (vagues-noires.jpg, topographie.jpg), « Pas de place » 5 s, croix de suppression toujours cliquable (Marché), Signal/01 refait (visage qui suit le curseur, texture métal, pavé de 12 raccourcis), familiar-tty interactif (onglet sh), F. Reserve : quantité personnalisable — jamais lancé

- [x] v0.5.3 : pastilles micro/caméra réelles (privacy.rs : registre Windows / pactl + /proc), météo Open-Meteo (ville au clic), langue du clavier — Rust jamais compilé
- [x] v0.5.4 : points « appli ouverte » dans le Dock (running.rs : tasklist / wmctrl, titres des fenêtres au survol), Démarrer : Épinglées / Récentes / A–Z — Rust jamais compilé
- [x] v0.6.0 : F. Reserve supprimé (et retiré des bureaux enregistrés) ; Signal/01 : mimiques vivantes + séquenceur 16 pas + touches 1–6 ; IA refaite (auto-détection Ollama/LM Studio, clés OpenAI/Claude/Gemini/OpenRouter, streaming fetch + AbortController, Stop, historique, Alt+Espace, voyant couplé au visage) ; Calendrier connectable (.ics / Google, création d'événements) ; toasts 2,5 s ; icônes SVG de secours ; barre du haut sans chevauchement avec l'île ; README.md. Testé dans Chromium (25 contrôles) ; Rust (ai.rs, main.rs : fetch_text, Anthropic) **jamais compilé**
- [x] v0.7.0 : palette Ctrl+K, Focus/Pomodoro, thème+profil auto, veille, voix, personnalités + pouvoirs IA confirmables, 8 widgets (widgets2.js), séquenceur A–D, visage contextuel. 23 contrôles Chromium. Non fait : CPU/RAM système (Rust), miniatures de fenêtres, effet Genie, widget Studio avancé
- [x] v0.7.1 : micro réparé (bascule auto moteur vocal → enregistrement Whisper → Win+H ; testé avec micro simulé), visage simplifié
- [x] v0.8.0 : plus.js (conversions, recherche web, ambiances sonores, pause, mode économie, export/import), widget Séances ; 14 contrôles Chromium
- [x] v0.9.0 : widgets3.js (9 widgets), more.js (thèmes, teinte chaude, zoom, veille auto, confettis, mémoire IA, aide, sauvegarde auto, ajout de widgets par palette) ; 20 contrôles Chromium
- [x] v0.10.0 : widgets4.js (6 widgets), more2.js (rappels, commandes perso, snippets) ; 12 contrôles Chromium
- [x] v0.11.0 : widgets5.js (5 widgets), more3.js (conversations IA, zen, dates, hasard) ; correctif boutons ✕ invisibles (.del → .xb) ; 17 contrôles Chromium
- [x] v0.12.0 : safeCalc (plus d'eval), isolation des erreurs de widgets, errlog/diag, réparation, thème contraste, palette récents ; suite complète rejouée sous la CSP Tauri (13 + 8 contrôles)
- [ ] Pas fait : icônes de la zone de notification, vraies miniatures de fenêtres (API DWM)

## À faire — dans l'ordre
- [ ] **1. Première compilation sur le PC** : double-clic sur `INSTALLER.bat`, noter l'étape et l'erreur éventuelles (le Rust n'a jamais été compilé)
- [ ] 1b. **Linux** : `./INSTALLER.sh` puis la liste « À tester en premier » de `LISEZ-MOI-LINUX.md`
- [ ] 2. Corriger les erreurs Rust remontées (une à la fois)
- [ ] 3. Tester sur le vrai PC : mode Bureau (barre des tâches, Win+D), choix de l'écran, icônes, musique, volume, Wi-Fi/Bluetooth
- [ ] 4. Tester l'assistant IA avec Ollama (RTX 3090 : modèle ~30 milliards)

## Idées (non commencées)
- IA : micro, mot-clé d'appel, réponses en continu, pouvoirs limités par liste fixe
- Thème TTY avec programmes ; Dock sur le côté + effet Genie ; aperçu des fenêtres ; luminosité ; écran de verrouillage ; fonds animés ; Widget Studio
