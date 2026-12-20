#!/bin/zsh
# Bygger Paperhead.app (Mac) fra main.swift — ingen Xcode-projekt nødvendigt.
# Brug: ./byg.sh            → bygger Paperhead.app her i mappen
#        ./byg.sh installer  → … og lægger den i /Applications og starter den
# Nøglen kompileres ind fra ~/.config/hoved/noegle via Noegle.swift (gitignoreret).
# Broen til kalender/påmindelser (../paperhead-bro/PaperheadBro.swift) deles med iOS-appen.
set -e
cd "$(dirname "$0")"

APP="Paperhead.app"
IKON_KILDE="$HOME/apps/paperhead-ios/xcode/Assets.xcassets/AppIcon.appiconset/icon-1024.png"

echo "→ Nøgle…"
NOEGLE_FIL="$HOME/.config/hoved/noegle"
[ -f "$NOEGLE_FIL" ] || { echo "❌ Mangler $NOEGLE_FIL"; exit 1; }
umask 077
{ echo "// Genereret af byg.sh — gitignoreret, må aldrig committes."
  printf 'let apiNoegle = "%s"\n' "$(head -1 "$NOEGLE_FIL" | tr -d '[:space:]')"; } > Noegle.swift
umask 022

echo "→ Kompilerer…"
swiftc -O main.swift Noegle.swift ../paperhead-bro/PaperheadBro.swift -o Paperhead

echo "→ Bygger app-bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Paperhead "$APP/Contents/MacOS/Paperhead"
cp Info.plist "$APP/Contents/Info.plist"

echo "→ Laver ikon (.icns)…"
IKONSAET="$(mktemp -d)/Paperhead.iconset"
mkdir -p "$IKONSAET"
for S in 16 32 128 256 512; do
  sips -z $S $S "$IKON_KILDE" --out "$IKONSAET/icon_${S}x${S}.png" >/dev/null
  D=$((S * 2))
  sips -z $D $D "$IKON_KILDE" --out "$IKONSAET/icon_${S}x${S}@2x.png" >/dev/null
done
iconutil -c icns "$IKONSAET" -o "$APP/Contents/Resources/Paperhead.icns"
rm -rf "$(dirname "$IKONSAET")"

echo "→ Signerer (ad hoc)…"
codesign --force --sign - "$APP"

rm -f Paperhead
echo "✓ Færdig: $(pwd)/$APP"

if [[ "$1" == "installer" ]]; then
  echo "→ Lægger i /Applications…"
  osascript -e 'tell application "Paperhead" to quit' 2>/dev/null || true
  rm -rf /Applications/Paperhead.app
  ditto "$APP" /Applications/Paperhead.app
  open -a /Applications/Paperhead.app
  echo "✓ Paperhead kører fra /Applications"
fi
