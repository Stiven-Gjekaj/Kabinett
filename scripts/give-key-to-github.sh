#!/usr/bin/env bash
# Puts the Android key in the secrets of the repository, so that the release
# workflow can sign the APK: give-key-to-github.sh [FOLDER]
set -euo pipefail
cd "$(dirname "$0")/.."
folder=${1:-$HOME/Kabinett-Android-Key}
base64 < "$folder/kabinett.jks" | gh secret set ANDROID_KEY
sed -n 's/^storePassword=//p' "$folder/key.properties" | tr -d '\n' |
  gh secret set ANDROID_KEY_PASSWORD
echo "GitHub can now sign the APK of a release."
