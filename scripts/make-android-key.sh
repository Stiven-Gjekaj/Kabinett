#!/usr/bin/env bash
# Makes the Android signing key of the releases: make-android-key.sh [FOLDER]
# Run it one time only. The key and its password stay in FOLDER, outside the
# repository. Android refuses an update that has a different key.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
folder=${1:-$HOME/Kabinett-Android-Key}
if [ -e "$folder" ]; then
  echo "The folder $folder exists. This script does not replace a key." >&2
  exit 1
fi
keytool=$(command -v keytool || true)
if ! "${keytool:-false}" -help > /dev/null 2>&1; then
  keytool="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
fi
if ! "$keytool" -help > /dev/null 2>&1; then
  echo "Install Java 17 or newer. It has the program keytool." >&2
  exit 1
fi

mkdir -p "$folder"
folder=$(cd "$folder" && pwd)
password=$(openssl rand -hex 24)
KEY_PASSWORD=$password "$keytool" -genkeypair -keystore "$folder/kabinett.jks" \
  -storetype PKCS12 -alias kabinett -keyalg RSA -keysize 4096 -validity 20000 \
  -dname "CN=Kabinett" -storepass:env KEY_PASSWORD -keypass:env KEY_PASSWORD
cat > "$folder/key.properties" <<TEXT
storeFile=$folder/kabinett.jks
storePassword=$password
keyAlias=kabinett
keyPassword=$password
TEXT

echo "The key is in $folder."
echo "Copy this folder to a second safe place now. See docs/release.md."
