# Point de reprise v0.6.0 (22 nov. 2026)
Fait : voir `documentation/TASKS.md` (ligne v0.6.0). Sauvegardes intermédiaires : `_checkpoints/` (dépôt de travail).
Vérifié : syntaxe JS/JSON/CSS/bash ; 25 contrôles automatisés dans Chromium (IA streaming avec faux Ollama, Stop, hors ligne, historique, calendrier, toast, panneaux, séquenceur) ; identifiants HTML et commandes Rust cohérents.
NON vérifié : compilation Rust (`fetch_text`, branche `anthropic` de `ai.rs`), lancement réel sous Tauri/Windows/Linux, flux IA depuis l'origine `http://tauri.localhost` (CORS Ollama : voir README).
Prochaine action : `INSTALLER.bat`, coller la première erreur de compilation éventuelle.

---
# Familiar Perso — point de reprise (21 novembre 2026)

## Dernière action
Audit du projet Tauri avant mise à jour, correctifs, et assemblage d'un zip complet.

## Fichiers modifiés
- `src-tauri/src/main.rs` : `list_monitors` — nom d'écran converti de façon valable pour toutes les versions de Tauri 2
- `src-tauri/src/media.rs` : `cover()` — conversion explicite vers `IRandomAccessStream` avant `Size()`
- `src-tauri/src/icons.rs` : script PowerShell — lecture de l'entrée standard en UTF-8 explicite
- `src-tauri/tauri.conf.json` : CSP + `connect-src ipc: http://ipc.localhost` ; version 0.4.1
- `src-tauri/Cargo.toml` : profil `release` (opt-level s, lto thin, strip) ; version 0.4.1
- `package.json` : version 0.4.1
- Ajoutés : `INSTALLER.bat`, `LANCER.bat`, `METTRE-A-JOUR.bat` (v2), `LISEZ-MOI.md` (remplace `README.md`), `POINT-DE-SAUVEGARDE.md`, `documentation/`

## Résultat des tests
- OK : `node --check src/app.js` ; JSON/TOML valides ; 68/68 identifiants HTML présents ; 15/15 commandes Rust appelées ; événements `media` et `spectrum` cohérents ; arguments camelCase (`baseUrl`, `apiKey`) corrects
- NON VÉRIFIÉ : aucune compilation Rust (pas de compilateur dans l'environnement de travail). Les appels à l'API Windows (`Activate`, `SetMute`, `DataReader`, radios) restent les points les plus fragiles.
- Les scripts `.bat` n'ont jamais été exécutés sous Windows.

## Prochaine action exacte
Sur le PC : double-clic sur `INSTALLER.bat`. En cas d'échec, copier la ligne « Une erreur est survenue a l'etape : … » et le message rouge qui la précède, puis les coller dans la conversation. Fichier cible probable : `src-tauri/src/media.rs` ou `sysctl.rs`.


---
## Ajout : portage Linux (21 nov. 2026)
- Nouveau `src-tauri/src/apps.rs` (liste, lancement, liens, réglages : Windows = code déplacé à l'identique ; autre = .desktop + gio/xdg-open). `main.rs` l'appelle ; `set_desktop_mode` ignore les échecs « derrière / barre des tâches » hors Windows.
- `media.rs` Linux : `playerctl -a metadata` (séparateur U+001F, choix du lecteur « Playing »), commandes `playerctl --player=`, pochette file:// ou https (reqwest), spectre via `parec -d @DEFAULT_MONITOR@` (FFT identique).
- `sysctl.rs` Linux : wpctl puis pactl ; nmcli ; bluetoothctl (+ rfkill). `icons.rs` Linux : Icon= du .desktop puis thèmes (PNG, SVG, data: URI complète). `app.js` accepte désormais une adresse `data:` renvoyée par `app_icons`.
- `Cargo.toml` : `cpal` réservé à Windows (plus besoin d'ALSA sous Linux). `tauri.conf.json` : icône `icons/icon.png` ajoutée. `package.json` : script `build:linux` (`--no-bundle`).
- Scripts : `INSTALLER.sh`, `LANCER.sh` (`dev`, `--safe-gpu`), `METTRE-A-JOUR.sh`. Doc : `LISEZ-MOI-LINUX.md`.
- Vérifié : `bash -n`, `node --check`, rustfmt (syntaxe), et exécution réelle de apps/icons/sysctl/media (avec bibliothèques factices pour tauri, serde, reqwest, rustfft). NON vérifié : compilation avec les vraies bibliothèques, lancement sous Linux, mode Bureau, Windows après modification (main.rs/apps.rs/Cargo.toml touchés : à recompiler sur le PC).
