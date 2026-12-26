#!/usr/bin/env bash
# Exports the Android APK. Needs: godot (in $GODOT), export templates, ANDROID_HOME, JAVA_HOME.
# Signs with your key when KEYSTORE_B64 & co are set (gittool option 20), else with a temporary key.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
NUM=${BUILD_NUMBER:-1}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

sed -i "s|^version/code=.*|version/code=$NUM|; s|^version/name=.*|version/name=\"1.0.$NUM\"|" export_presets.cfg

keytool -genkeypair -keystore "$TMP/temp.jks" -alias temp -storepass android -keypass android \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Temp" >/dev/null 2>&1

mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/godot"
cat > "${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.8.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$TMP/temp.jks"
export/android/debug_keystore_user = "temp"
export/android/debug_keystore_pass = "android"
EOF

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$TMP/temp.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=temp
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android

mkdir -p build
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Android build/AmbushArena.apk
test -s build/AmbushArena.apk

APKSIGNER=$(command -v apksigner || ls "$ANDROID_HOME"/build-tools/*/apksigner | sort -V | tail -1)
if [ -n "${KEYSTORE_B64:-}" ]; then
  echo "$KEYSTORE_B64" | base64 -d > "$TMP/release.jks"
  "$APKSIGNER" sign --ks "$TMP/release.jks" --ks-key-alias "$KEY_ALIAS" \
    --ks-pass env:KEYSTORE_PASSWORD --key-pass env:KEY_PASSWORD build/AmbushArena.apk
  echo "Signed with your key."
else
  echo "No signing key: temporary signature (cannot update an installed app)."
fi
"$APKSIGNER" verify build/AmbushArena.apk
rm -f build/*.idsig
