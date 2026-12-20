#!/bin/bash
# Baut TonBlick.app nach build/ (ohne Xcode, nur mit den Command Line Tools)
#   ./build.sh            nur bauen
#   ./build.sh install    zusätzlich nach /Applications/TonBlick.app kopieren (laufende App wird neu gestartet)
# Bundle-ID local.tonblick, Einstellungen in den UserDefaults, Log in ~/Library/Logs/TonBlick.log.
set -euo pipefail
ACTION="${1:-}"
cd "$(dirname "$0")"
VERSION=$(sed -n 's/^let appVersion = "\(.*\)"/\1/p' Sources/TonBlickApp/Model.swift)
BUILD_NR=$(date +%Y%m%d%H%M)
BUNDLE_ID=local.tonblick

# Liegt der gemeinsame Baukasten daneben (Entwicklung), die Kopie in Vendor/ auf seinen Stand bringen
if [ -d ../Baukasten/Sources ]; then
  rsync -a --delete ../Baukasten/Sources ../Baukasten/Package.swift Vendor/Baukasten/
fi

swift build -c release --arch arm64 --product TonBlick
BIN="$(swift build -c release --arch arm64 --show-bin-path)"

APP=build/TonBlick.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/TonBlick" "$APP/Contents/MacOS/TonBlick"
cp Resources/TonBlick.icns "$APP/Contents/Resources/"
# Hilfsbibliothek für Titel, Cover und Knöpfe (wird von /usr/bin/perl geladen, siehe Helper/NowPlaying.m)
clang -dynamiclib -fobjc-arc -O2 -arch arm64 -mmacosx-version-min=14.0 -framework Foundation \
  Helper/NowPlaying.m -o "$APP/Contents/Resources/NowPlaying.dylib"

# LSUIElement: nur Menüleiste, kein Dock-Symbol
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>TonBlick</string>
  <key>CFBundleDisplayName</key><string>TonBlick</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleExecutable</key><string>TonBlick</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NR}</string>
  <key>CFBundleIconFile</key><string>TonBlick</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><true/>
  <key>NSAudioCaptureUsageDescription</key><string>TonBlick hört den Ton des Macs mit, damit der Pegel in der Menüleiste zur Musik tanzt. Es wird nichts aufgenommen oder gespeichert.</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
</dict>
</plist>
PLIST

SIGN="-"
if security find-identity -p codesigning 2>/dev/null | grep -q '"TonBlick Signing"'; then SIGN="TonBlick Signing"; fi
codesign --force --sign "$SIGN" "$APP/Contents/Resources/NowPlaying.dylib"
codesign --force --sign "$SIGN" --identifier "$BUNDLE_ID" "$APP"
codesign --verify --deep --strict "$APP"
du -sh "$APP"
echo "Fertig: $APP ($VERSION, Signatur: $([ "$SIGN" = "-" ] && echo "ad hoc" || echo "$SIGN"))"

if [ "$ACTION" = "install" ]; then
  DEST="/Applications/TonBlick.app"
  # Nur diese App ersetzen (erkennbar an der Bundle-ID), nichts Fremdes
  if [ -d "$DEST" ]; then
    OLD_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$DEST/Contents/Info.plist" 2>/dev/null || echo "")
    if [ "$OLD_ID" != "$BUNDLE_ID" ]; then echo "$DEST ist eine andere App und wird nicht überschrieben." >&2; exit 1; fi
  fi
  # Läuft die App, sanft beenden und nach der Installation wieder starten
  if pgrep -f "$DEST/Contents/MacOS/TonBlick" >/dev/null; then
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    for _ in $(seq 1 40); do pgrep -f "$DEST/Contents/MacOS/TonBlick" >/dev/null || break; sleep 0.25; done
    if pgrep -f "$DEST/Contents/MacOS/TonBlick" >/dev/null; then
      echo "Die App ließ sich nicht beenden – nicht installiert." >&2
      exit 1
    fi
  fi
  trap 'open "$DEST" && echo "Gestartet."' EXIT
  rm -rf "$DEST"
  ditto "$APP" "$DEST"
  echo "Installiert: $DEST"
fi

# Immer genau eine aktuelle Zip im build-Ordner (zum Weitergeben, z. B. als GitHub-Release)
if [ "$ACTION" = "install" ]; then
  rm -f build/TonBlick-*.zip
  ditto -c -k --keepParent "build/TonBlick.app" "build/TonBlick-$VERSION.zip"
  echo "Zip: build/TonBlick-$VERSION.zip"
fi
