#!/usr/bin/env bash
# Builds the file of one platform into the folder "release":
#   build-release.sh ios|macos|windows|linux|android
# Two more commands help the release workflow:
#   build-release.sh check TAG    compares the tag with the version of the app
#   build-release.sh notes TAG    prints the changelog of this version
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version: *\([^+]*\).*/\1/p' app/pubspec.yaml)
mkdir -p release
out=$PWD/release

case $1 in
  check)
    in_app=$(sed -n "s/^const appVersion = '\(.*\)';/\1/p" app/lib/data/services.dart)
    if [ "$2" != "v$version" ] || [ "$in_app" != "$version" ]; then
      echo "The tag is $2, pubspec.yaml has $version, and the app has $in_app." >&2
      exit 1
    fi
    if [ -z "$("$0" notes "$2")" ]; then
      echo "CHANGELOG.md has no text for $2." >&2
      exit 1
    fi
    ;;
  notes)
    awk -v start="## ${2#v} " '
      index($0, start) == 1 { on = 1; next }
      /^## / { on = 0 }
      on' CHANGELOG.md
    ;;
  ios)
    cd app && flutter build ios --release --no-codesign
    work=$(mktemp -d)
    mkdir "$work/Payload"
    cp -R build/ios/iphoneos/Runner.app "$work/Payload/"
    rm -f "$out/Kabinett.ipa"
    (cd "$work" && zip -qry "$out/Kabinett.ipa" Payload)
    rm -r "$work"
    ;;
  macos)
    cd app && flutter build macos --release
    bundle=$(ls -d build/macos/Build/Products/Release/*.app)
    codesign --verify --deep --strict "$bundle"
    lipo -archs "$bundle/Contents/MacOS/"*
    rm -f "$out/Kabinett-macOS.zip"
    ditto -c -k --keepParent "$bundle" "$out/Kabinett-macOS.zip"
    ;;
  windows)
    cd app && flutter build windows --release
    cd build/windows/x64/runner && rm -rf Kabinett && cp -R Release Kabinett
    rm -f "$out/Kabinett-Windows.zip"
    7z a -bso0 "$(cygpath -w "$out/Kabinett-Windows.zip")" Kabinett
    ;;
  linux)
    cd app && flutter build linux --release
    cd build/linux/x64/release && rm -rf Kabinett && cp -R bundle Kabinett
    tar -czf "$out/Kabinett-Linux.tar.gz" Kabinett
    ;;
  android)
    # An update needs the same key, so there is no APK without the real key.
    if [ ! -f app/android/key.properties ]; then
      echo "There is no app/android/key.properties, so there is no APK."
      exit 0
    fi
    # Phones have ARM processors. Without the files for x86, the APK is smaller.
    cd app && flutter build apk --release --target-platform android-arm,android-arm64
    cp build/app/outputs/flutter-apk/app-release.apk "$out/Kabinett.apk"
    ;;
  *)
    echo "There is no target $1." >&2
    exit 1
    ;;
esac
