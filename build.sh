#!/bin/bash
# Builds Memento.app.
#   ./build.sh            build, sign with your first codesigning identity, install into ~/Applications
#   ./build.sh --release  build, sign ad-hoc, pack build/Memento-<version>.dmg for a GitHub release
#                         (needs uv: brew install uv)
set -euo pipefail
cd "$(dirname "$0")"

RELEASE=false
if [ "${1:-}" = "--release" ]; then
  RELEASE=true
fi

APP=build/Memento.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/Info.plist"

mkdir -p "$APP/Contents/Resources"
rm -rf build/AppIcon.iconset
swift Tools/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

find Sources -name '*.swift' -print0 | xargs -0 swiftc -O -wmo -swift-version 5 -target arm64-apple-macos26 \
  -o "$APP/Contents/MacOS/Memento"

if $RELEASE; then
  # Ad-hoc: a personal certificate would put its owner's name into a public download.
  codesign --force --sign - "$APP"
  VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
  DMG="build/Memento-$VERSION.dmg"
  rm -f "$DMG"
  if ! command -v uvx >/dev/null; then
    echo "uvx not found: install uv (brew install uv) to build the disk image" >&2
    exit 1
  fi
  uvx dmgbuild@2.0.0 -s Tools/dmg/settings.py -D app="$APP" Memento "$DMG"
  echo "Packed $DMG"
  exit 0
fi

# A real identity keeps the Screen Recording permission across rebuilds; ad-hoc loses it.
IDENTITY=$(security find-identity -v -p codesigning | awk 'NR==1 && /"/ {print $2}')
codesign --force --sign "${IDENTITY:--}" "$APP"

mkdir -p ~/Applications
pkill -x Memento || true
rm -rf ~/Applications/Memento.app
cp -R "$APP" ~/Applications/Memento.app
echo "Installed ~/Applications/Memento.app"
