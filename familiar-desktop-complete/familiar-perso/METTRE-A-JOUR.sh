#!/usr/bin/env bash
# Applique un zip de mise a jour (sauvegarde, copie, recompilation, relance).
# Usage : ./METTRE-A-JOUR.sh [chemin/vers/mise-a-jour.zip]   (par defaut : mise-a-jour.zip a cote du script)
cd "$(dirname "$(readlink -f "$0")")" || exit 1
ZIP="${1:-$PWD/mise-a-jour.zip}"
DEST="$PWD"

[ -f package.json ] || { echo "Ce dossier n'est pas le projet complet : package.json est introuvable."; exit 1; }
[ -f "$ZIP" ] || { echo "Fichier de mise a jour introuvable : $ZIP"; echo "Placez mise-a-jour.zip dans ce dossier ou passez son chemin en argument."; exit 1; }

B="$DEST/sauvegardes/$(date +%Y%m%d-%H%M)"
echo "Sauvegarde de src et src-tauri/src dans « sauvegardes »..."
mkdir -p "$B" && cp -a src "$B/src" && cp -a src-tauri/src "$B/src-tauri-src" \
  || { echo "La sauvegarde a echoue : mise a jour annulee, rien n'a ete modifie."; exit 1; }

echo "Application de la mise a jour..."
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if command -v unzip >/dev/null 2>&1; then unzip -q -o "$ZIP" -d "$T"
elif command -v python3 >/dev/null 2>&1; then python3 -m zipfile -e "$ZIP" "$T"
else echo "Ni unzip ni python3 : installez unzip."; exit 1; fi
[ $? -eq 0 ] || { echo "Le zip n'a pas pu etre extrait."; exit 1; }

n=$(find "$T" -mindepth 1 -maxdepth 1 | wc -l)
SRC="$T"
if [ "$n" -eq 1 ] && [ -d "$(find "$T" -mindepth 1 -maxdepth 1)" ]; then SRC="$(find "$T" -mindepth 1 -maxdepth 1)"; fi
cp -a "$SRC"/. "$DEST"/ || { echo "La copie a echoue. Vos anciens fichiers sont dans « sauvegardes »."; exit 1; }
chmod +x "$DEST"/*.sh 2>/dev/null

echo "Mise a jour appliquee. Recompilation..."
"$DEST/INSTALLER.sh" --rebuild || exit 1
EXE="$DEST/src-tauri/target/release/familiar-perso"
[ -x "$EXE" ] && { nohup "$EXE" >/dev/null 2>&1 & disown 2>/dev/null; }
exit 0
