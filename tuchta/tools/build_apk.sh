#!/bin/bash
# Compila y firma el APK. Requiere godot 4.6.3 + plantillas, Android SDK y estas variables:
#   KEYSTORE, KEY_ALIAS, KEY_PASS  (nunca se guardan en el repositorio)
set -e; cd "$(dirname "$0")/../game"; mkdir -p ../build
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS"
godot --headless --path . --export-release Android ../build/TUCHTA_CARTEL_DE_CHIAPAS.apk
