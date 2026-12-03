#!/usr/bin/env bash
# Lance Familiar Perso sous Linux (installe / recompile automatiquement si necessaire).
# Usage : ./LANCER.sh            lancement normal
#         ./LANCER.sh dev        mode developpement
#         ./LANCER.sh --safe-gpu fenetre blanche ou noire : desactive l'acceleration DMABUF de WebKitGTK
cd "$(dirname "$(readlink -f "$0")")" || exit 1
EXE="src-tauri/target/release/familiar-perso"
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

MODE=""
for a in "$@"; do
  case "$a" in
    dev) MODE=dev ;;
    --safe-gpu) export WEBKIT_DISABLE_DMABUF_RENDERER=1 ;;
  esac
done

if [ ! -f package.json ]; then
  echo "Ce dossier n'est pas le projet complet : package.json est introuvable."
  exit 1
fi

if [ "$MODE" = "dev" ]; then
  echo "Lancement en mode developpement (premiere fois : 5 a 10 minutes). Quitter : Ctrl+Alt+Q ou Ctrl+C."
  npm run dev
  exit $?
fi

# Outils ou dependances manquants : installation complete.
if [ ! -d node_modules ] || ! command -v cargo >/dev/null 2>&1; then
  echo "Premiere utilisation : installation des outils necessaires..."
  "$PWD/INSTALLER.sh" || exit 1
elif [ ! -x "$EXE" ] || [ -n "$(find src src-tauri/src src-tauri/Cargo.toml src-tauri/tauri.conf.json package.json -type f -newer "$EXE" -print -quit 2>/dev/null)" ]; then
  echo "Nouvelle version a compiler (quelques minutes)..."
  "$PWD/INSTALLER.sh" --rebuild || exit 1
fi

[ -x "$EXE" ] || { echo "Application introuvable : $EXE"; exit 1; }
nohup "$EXE" >/dev/null 2>&1 &
disown 2>/dev/null
exit 0
