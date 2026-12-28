#!/usr/bin/env bash
# Vérifie la confidentialité :
#  1. aucune bibliothèque de pub / pistage dans pubspec.lock ;
#  2. aucun appel réseau dans le code, sauf les taux de change et l'envoi au second cerveau ;
#  3. si les APK existent : permissions (aucune INTERNET dans offline).
# Sort en erreur au premier problème.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "ÉCHEC : $*" >&2; exit 1; }

BLACK='firebase|google_mobile_ads|admob|facebook|crashlytics|sentry|amplitude|mixpanel|appsflyer|adjust|onesignal|segment|datadog|bugsnag|analytics|unity_ads|applovin'
if grep -Eiq "^  ($BLACK)" pubspec.lock; then
  grep -Ei "^  ($BLACK)" pubspec.lock
  fail "dépendance de pub ou de pistage trouvée"
fi
echo "OK  aucune dépendance de pub ou de pistage ($(grep -c '^  [a-z_]*:$' pubspec.lock) paquets)"

NET=$(grep -rlE "HttpClient|package:http/|dart:io.*Socket|WebSocket|Uri\.https" lib | grep -v -e online_rates_io.dart -e features/sync/second_brain.dart || true)
[ -z "$NET" ] || fail "appel réseau inattendu dans : $NET"
echo "OK  seuls les taux de change et le second cerveau parlent au réseau (et seulement si ONLINE=true)"

AAPT=$(ls -d "${ANDROID_HOME:-/opt/android-sdk}"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1 || true)
for v in offline online; do
  apk=build/app/outputs/flutter-apk/app-$v-release.apk
  [ -f "$apk" ] || { echo "--  $apk absent (pas encore compilé)"; continue; }
  [ -n "$AAPT" ] || fail "aapt2 introuvable"
  perms=$("$AAPT" dump permissions "$apk" | grep -o "name='[^']*'" | cut -d"'" -f2 | sort -u)
  echo "Permissions $v :"; echo "$perms" | sed 's/^/    /'
  if [ "$v" = offline ] && echo "$perms" | grep -q 'android.permission.INTERNET'; then
    fail "la version offline demande INTERNET"
  fi
done
echo "Confidentialité : tout est vert."
