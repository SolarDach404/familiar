#!/usr/bin/env bash
# Installe Flutter stable + Android SDK dans /opt. Idempotent.
set -euo pipefail
FLUTTER_VER=3.50.2
CMDLINE=commandlinetools-linux-17093898_latest.zip
mkdir -p /opt && cd /opt
if [ ! -x /opt/flutter/bin/flutter ]; then
  curl -fsSL -o /tmp/flutter.tar.xz "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VER}-stable.tar.xz"
  tar -xf /tmp/flutter.tar.xz -C /opt && rm /tmp/flutter.tar.xz
fi
git config --global --add safe.directory /opt/flutter || true
export ANDROID_HOME=/opt/android-sdk
if [ ! -x $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager ]; then
  mkdir -p $ANDROID_HOME/cmdline-tools
  curl -fsSL -o /tmp/clt.zip "https://dl.google.com/android/repository/${CMDLINE}"
  unzip -q -o /tmp/clt.zip -d $ANDROID_HOME/cmdline-tools && rm /tmp/clt.zip
  rm -rf $ANDROID_HOME/cmdline-tools/latest && mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest
fi
export PATH=/opt/flutter/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH
yes | sdkmanager --licenses >/dev/null || true
sdkmanager "platform-tools" "platforms;android-36" "platforms;android-37.0" "build-tools;36.0.0" >/dev/null
flutter config --no-analytics --android-sdk $ANDROID_HOME >/dev/null
dart --disable-analytics >/dev/null 2>&1 || true
flutter precache --android --web
flutter doctor -v
