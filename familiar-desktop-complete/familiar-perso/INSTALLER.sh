#!/usr/bin/env bash
# Installation de Familiar Perso sous Linux : installe ce qui manque, puis compile l'application.
# Usage : ./INSTALLER.sh        (premiere fois : 10 a 30 minutes ; sudo est demande pour les paquets)
#         ./INSTALLER.sh --rebuild   (recompile seulement, sans message final)
cd "$(dirname "$(readlink -f "$0")")" || exit 1
QUIET=""; RPM=""; NORPM=""
for a in "$@"; do [ "$a" = "--rebuild" ] && QUIET=1; [ "$a" = "--rpm" ] && RPM=1; [ "$a" = "--no-rpm" ] && NORPM=1; done
STEP="demarrage"

fail() {
  echo
  echo " Une erreur est survenue a l'etape : $STEP"
  echo " Copiez le message d'erreur affiche plus haut et envoyez-le moi."
  exit 1
}

if [ ! -f package.json ]; then
  echo "Ce dossier n'est pas le projet complet : package.json est introuvable."
  exit 1
fi

echo
echo " ================================================"
echo "   Installation de Familiar Perso (Linux)"
echo " ================================================"
echo " Ce script installe ce qui manque, puis compile l'application."
echo

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

have() { command -v "$1" >/dev/null 2>&1; }
# Fedora / RHEL : on cree un vrai paquet .rpm (application installee, epinglable). --no-rpm pour l'eviter.
[ -z "$NORPM" ] && have dnf && RPM=1

# ---------- 1. Bibliotheques et outils systeme ----------
STEP="paquets systeme"
need_sys=""
have cc || need_sys=1
have curl || need_sys=1
have pkg-config || need_sys=1
pkg-config --exists webkit2gtk-4.1 2>/dev/null || need_sys=1
pkg-config --exists gtk+-3.0 2>/dev/null || need_sys=1
pkg-config --exists librsvg-2.0 2>/dev/null || need_sys=1

OPT=""   # outils facultatifs (musique, son)
have playerctl || OPT=1
have parec || OPT=1

. /etc/os-release 2>/dev/null
FAMILY="${ID:-} ${ID_LIKE:-}"
if [ -n "$need_sys" ]; then
  echo "[1/5] Installation des paquets systeme (mot de passe administrateur demande)..."
  case "$FAMILY" in
    *debian*|*ubuntu*)
      $SUDO apt-get update || fail
      $SUDO apt-get install -y build-essential curl wget file pkg-config libssl-dev libxdo-dev \
        libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev unzip xdg-utils libglib2.0-bin || fail ;;
    *fedora*|*rhel*)
      $SUDO dnf install -y @c-development curl wget file pkgconf-pkg-config openssl-devel libxdo-devel \
        webkit2gtk4.1-devel libappindicator-gtk3-devel librsvg2-devel unzip xdg-utils glib2 || fail ;;
    *arch*)
      $SUDO pacman -S --needed --noconfirm base-devel curl wget file openssl xdotool \
        webkit2gtk-4.1 libappindicator-gtk3 librsvg unzip xdg-utils glib2 || fail ;;
    *suse*)
      $SUDO zypper install -y -t pattern devel_basis
      $SUDO zypper install -y curl wget file pkg-config libopenssl-devel xdotool-devel \
        webkit2gtk3-devel libappindicator3-devel librsvg-devel unzip xdg-utils glib2-tools || fail ;;
    *)
      echo " Distribution non reconnue (${ID:-inconnue})."
      echo " Installez a la main : compilateur C, pkg-config, curl, webkit2gtk 4.1 (dev), gtk3 (dev),"
      echo " librsvg (dev), libssl (dev), puis relancez ce script."
      fail ;;
  esac
else
  echo "[1/5] Paquets systeme : deja installes."
fi

# Facultatif (musique et ondes sonores) : un echec ici ne bloque pas l'installation.
if [ -n "$OPT" ]; then
  echo "      Paquets facultatifs : playerctl (musique) et parec (ondes sonores)..."
  case "$FAMILY" in
    *debian*|*ubuntu*) $SUDO apt-get install -y playerctl pulseaudio-utils ;;
    *fedora*|*rhel*)   $SUDO dnf install -y playerctl pulseaudio-utils ;;
    *arch*)            $SUDO pacman -S --needed --noconfirm playerctl libpulse ;;
    *suse*)            $SUDO zypper install -y playerctl pulseaudio-utils ;;
  esac || echo "      (non installes : la musique ou les ondes reelles seront indisponibles)"
fi

# ---------- 2. Node.js ----------
STEP="Node.js"
node_ok() { have node && [ "$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -ge 18 ]; }
if ! node_ok; then
  echo "[2/5] Installation de Node.js..."
  case "$FAMILY" in
    *debian*|*ubuntu*) $SUDO apt-get install -y nodejs npm ;;
    *fedora*|*rhel*)   $SUDO dnf install -y nodejs npm ;;
    *arch*)            $SUDO pacman -S --needed --noconfirm nodejs npm ;;
    *suse*)            $SUDO zypper install -y nodejs npm ;;
  esac
  if ! node_ok; then
    echo
    echo " Node.js 18 ou plus recent est necessaire et la version du systeme est trop ancienne (ou absente)."
    echo " Installez-le avec nvm (une ligne, sans droits administrateur) : https://github.com/nvm-sh/nvm"
    echo "   puis : nvm install --lts   et relancez ./INSTALLER.sh"
    fail
  fi
else
  echo "[2/5] Node.js : deja installe ($(node -v))."
fi

# ---------- 3. Rust ----------
STEP="Rust"
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
if ! have cargo; then
  echo "[3/5] Installation de Rust (rustup)..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal || fail
  . "$HOME/.cargo/env" || fail
else
  echo "[3/5] Rust : deja installe ($(cargo --version))."
fi
have cargo || fail

# ---------- 4. Dependances du projet + icones ----------
STEP="npm install"
echo "[4/5] Installation des dependances du projet..."
npm install --no-audit --no-fund || fail

STEP="icones"
if [ ! -f src-tauri/icons/icon.png ]; then
  [ -f icone.png ] || fail
  npm run tauri icon icone.png || fail
fi

# ---------- 5. Compilation ----------
STEP="compilation"
echo "[5/5] Compilation de l'application. Patience (la premiere fois est longue)..."
if [ -n "$RPM" ]; then
  rm -f src-tauri/target/release/bundle/rpm/*.rpm
  if npm run build:rpm && ls src-tauri/target/release/bundle/rpm/*.rpm >/dev/null 2>&1 \
     && $SUDO rpm -Uvh --replacepkgs src-tauri/target/release/bundle/rpm/*.rpm; then
    echo
    echo " Termine ! « Familiar Perso » est installe comme une vraie application."
    echo " Activites > cherchez « Familiar » > clic droit > Ajouter aux favoris pour l'epingler."
    exit 0
  fi
  echo " Paquet RPM impossible : installation classique a la place."
fi
npm run build:linux || fail

# Raccourci dans le menu des applications (facultatif)
APPDIR="$(pwd)"
mkdir -p "$HOME/.local/share/applications" 2>/dev/null && cat > "$HOME/.local/share/applications/familiar-perso.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Familiar Perso
Comment=Bureau personnel : Dock, widgets, themes, musique
Exec=$APPDIR/LANCER.sh
Path=$APPDIR
Icon=$APPDIR/icone.png
Terminal=false
Categories=Utility;
DESK

echo
echo " Termine !"
if [ -z "$QUIET" ]; then
  echo " Pour lancer Familiar Perso : ./LANCER.sh   (ou « Familiar Perso » dans le menu des applications)"
  echo " Si la fenetre reste blanche ou noire : ./LANCER.sh --safe-gpu"
fi
exit 0
