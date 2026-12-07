#!/usr/bin/env bash
# Contrôle vie privée. Échoue (code ≠ 0) si :
#   1. l'APK « offline » demande la permission INTERNET (vérifié avec aapt2) ;
#   2. pubspec.lock contient un paquet de pub, de pistage ou d'analyse.
# Affiche aussi toutes les dépendances (directes et transitives) pour relecture.
#
# Usage : tool/privacy_check.sh [chemin/vers/app-offline-release.apk]
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0
APK="${1:-build/app/outputs/flutter-apk/app-offline-release.apk}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}"
AAPT2="$(ls "$SDK"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1 || true)"

echo "== 1. Permissions de l'APK offline"
if [[ ! -f "$APK" ]]; then
  echo "ÉCHEC : APK introuvable ($APK). Lance d'abord : flutter build apk --flavor offline --release"
  fail=1
elif [[ -z "$AAPT2" ]]; then
  echo "ÉCHEC : aapt2 introuvable dans $SDK/build-tools"
  fail=1
else
  perms="$("$AAPT2" dump permissions "$APK")"
  echo "$perms" | sed 's/^/   /'
  if echo "$perms" | grep -c "android.permission.INTERNET" >/dev/null; then
    echo "ÉCHEC : l'APK offline demande INTERNET"
    fail=1
  else
    echo "OK : pas de permission INTERNET"
  fi
  manifest="$("$AAPT2" dump xmltree "$APK" --file AndroidManifest.xml)"
  if echo "$manifest" | grep -c "allowBackup(0x01010280)=false" >/dev/null; then
    echo "OK : allowBackup=false"
  else
    echo "ÉCHEC : allowBackup n'est pas à false"
    fail=1
  fi
  if unzip -l "$APK" | grep -c "lib/arm64-v8a/libsqlite3mc.so" >/dev/null; then
    echo "OK : SQLite chiffré (libsqlite3mc.so) embarqué"
  else
    echo "ÉCHEC : libsqlite3mc.so absent (base non chiffrée ?)"
    fail=1
  fi
fi

echo
echo "== 2. Paquets interdits dans pubspec.lock"
# Liste noire : publicité, pistage, analytics, crash-reporting, réseaux sociaux.
BLACKLIST='firebase|google_mobile_ads|admob|sentry|appsflyer|facebook|amplitude|mixpanel|segment_analytics|analytics|crashlytics|bugsnag|datadog|onesignal|branch_io|flurry|adjust_sdk|unity_ads|applovin|ironsource|posthog|instabug|newrelic|smartlook|uxcam|google_sign_in|play_install_referrer'
packages="$(grep -E '^  [a-z0-9_]+:$' pubspec.lock | tr -d ' :')"
bad="$(echo "$packages" | grep -E "$BLACKLIST" || true)"
if [[ -n "$bad" ]]; then
  echo "ÉCHEC : paquets interdits trouvés :"
  echo "$bad" | sed 's/^/   /'
  fail=1
else
  echo "OK : aucun paquet de pub, pistage ou analytics"
fi

echo
echo "== 3. Toutes les dépendances ($(echo "$packages" | wc -l) paquets)"
awk '/^  [a-z0-9_]+:$/{name=$1; sub(":","",name)} /^    dependency:/{dep=$0; sub(/^ *dependency: */,"",dep); gsub("\"","",dep)} /^    version:/{v=$2; gsub("\"","",v); printf "   %-36s %-10s %s\n", name, v, dep}' pubspec.lock

echo
if [[ $fail -ne 0 ]]; then
  echo "RÉSULTAT : ÉCHEC"
  exit 1
fi
echo "RÉSULTAT : OK"
