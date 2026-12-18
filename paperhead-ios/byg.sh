#!/bin/zsh
# Bygger Paperhead.app til iOS med Xcode-projektet (xcode/Paperhead.xcodeproj).
# Brug:  ./byg.sh            → bygger til simulatoren og starter den i "iPhone 17 Pro"
#        ./byg.sh iphone     → bygger signeret til din iPhone og installerer via kabel/wifi
# Kræver ~/.config/hoved/noegle (nøglen kompileres ind via hovedet-watch/lav-noegle.sh — gitignoreret).
# Siri-delen (App Intents) virker kun med xcodebuild — rå swiftc laver ikke Metadata.appintents.
set -e
cd "$(dirname "$0")"

SIM="iPhone 17 Pro"
BUNDLE="dk.ditzel.paperhead"
UD="$(pwd)/xcode/build"

../hovedet-watch/lav-noegle.sh

if [[ "$1" == "iphone" ]]; then
  echo "→ Bygger til iPhone (signeret, team fra projektet)…"
  xcodebuild -project xcode/Paperhead.xcodeproj -scheme Paperhead -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$UD" -allowProvisioningUpdates build | tail -3
  APP="$UD/Build/Products/Release-iphoneos/Paperhead.app"
  ENHED="$(xcrun devicectl list devices 2>/dev/null | grep -i iphone | grep -v -i unavailable | head -1 | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9A-F-]{36}$/) print $i}')"
  [[ -n "$ENHED" ]] || { echo "❌ Ingen iPhone tilsluttet (kabel eller samme wifi) — se LÆSMIG.md"; exit 1; }
  echo "→ Installerer på $ENHED…"
  xcrun devicectl device install app --device "$ENHED" "$APP"
  xcrun devicectl device process launch --device "$ENHED" "$BUNDLE" || true
  echo "✓ Paperhead ligger på telefonen. Prøv: »Hey Siri, Paperhead«"
else
  echo "→ Bygger til simulatoren…"
  xcodebuild -project xcode/Paperhead.xcodeproj -scheme Paperhead -configuration Debug \
    -destination "platform=iOS Simulator,name=$SIM" -derivedDataPath "$UD" build | tail -3
  APP="$UD/Build/Products/Debug-iphonesimulator/Paperhead.app"
  xcrun simctl boot "$SIM" 2>/dev/null || true
  open -a Simulator
  xcrun simctl install "$SIM" "$APP"
  xcrun simctl launch "$SIM" "$BUNDLE"
  echo "✓ Paperhead kører i simulatoren ($SIM)"
fi
