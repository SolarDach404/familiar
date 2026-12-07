#!/usr/bin/env bash
# Compile les deux APK signés : offline (sans Internet) et online (taux de change).
# Usage : tool/build_apks.sh        (depuis appli-budget/app)
# Crée la clé de signature au premier lancement si elle n'existe pas.
# La clé (android/budget-release.jks) et android/key.properties ne vont
# JAMAIS dans Git : garde-les précieusement (sans elles, impossible de
# mettre à jour l'appli sans la désinstaller).
set -euo pipefail
cd "$(dirname "$0")/.."

KEYPROPS=android/key.properties
if [ ! -f "$KEYPROPS" ]; then
  echo "Création d'une clé de signature locale…"
  PASS=$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24)
  keytool -genkeypair -v -keystore android/budget-release.jks -storetype JKS \
    -alias budget -keyalg RSA -keysize 4096 -validity 36500 \
    -storepass "$PASS" -keypass "$PASS" -dname "CN=Budget, O=Perso, C=FR" >/dev/null
  cat > "$KEYPROPS" <<PROPS
storeFile=budget-release.jks
storePassword=$PASS
keyAlias=budget
keyPassword=$PASS
PROPS
  chmod 600 "$KEYPROPS" android/budget-release.jks
  echo "Clé créée : android/budget-release.jks (mot de passe dans $KEYPROPS)."
fi

# Numéro de version interne (versionCode) qui augmente tout seul à chaque
# compilation (minutes depuis 1970) : Android installe alors le nouvel APK
# par-dessus l'ancien, sans perdre les données (même clé de signature).
BUILD_NUMBER=${BUILD_NUMBER:-$(( $(date +%s) / 60 ))}
echo "Numéro de compilation : $BUILD_NUMBER"

flutter build apk --release --flavor offline --build-number="$BUILD_NUMBER"
flutter build apk --release --flavor online --dart-define=ONLINE=true --build-number="$BUILD_NUMBER"

mkdir -p dist
cp build/app/outputs/flutter-apk/app-offline-release.apk dist/budget-offline.apk
cp build/app/outputs/flutter-apk/app-online-release.apk dist/budget-online.apk
sha256sum dist/*.apk
tool/privacy_check.sh
