#!/usr/bin/env bash
# Télécharge sqlite3.wasm (version web de démo, pour les captures d'écran uniquement).
set -euo pipefail
cd "$(dirname "$0")/.."
V=$(grep -A7 "^  sqlite3:" pubspec.lock | grep "version:" | head -1 | cut -d\" -f2)
curl -fsSL -o web/sqlite3.wasm "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-$V/sqlite3.wasm"
echo "web/sqlite3.wasm ($V) téléchargé"
