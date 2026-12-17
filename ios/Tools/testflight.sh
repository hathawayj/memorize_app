#!/bin/bash
# Archive MemoryVerse and upload it to TestFlight.
#
#   ios/Tools/testflight.sh <KEY_ID> <ISSUER_ID> </path/to/AuthKey_XXXX.p8>
#
# Needs ios/Local.xcconfig with DEVELOPMENT_TEAM, and an App Store Connect API key (App Manager role).
set -euo pipefail
KEY_ID="$1"; ISSUER="$2"; KEY_PATH="$3"
cd "$(dirname "$0")/.."
TEAM=$(grep -E '^DEVELOPMENT_TEAM' Local.xcconfig | sed 's/.*= *//')
BUILD=$(date +%y%m%d%H%M)
OUT=build-release
rm -rf "$OUT"; mkdir -p "$OUT"
xcodegen generate -q
cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
  <key>uploadSymbols</key><true/>
</dict></plist>
PLIST
AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER")
xcodebuild -project MemoryVerse.xcodeproj -scheme MemoryVerse -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$OUT/MemoryVerse.xcarchive" CURRENT_PROJECT_VERSION="$BUILD" "${AUTH[@]}" archive
xcodebuild -exportArchive -archivePath "$OUT/MemoryVerse.xcarchive" -exportOptionsPlist "$OUT/ExportOptions.plist" \
  -exportPath "$OUT/export" "${AUTH[@]}"
echo "Uploaded build $BUILD. It appears in App Store Connect > TestFlight after processing (usually 5-15 minutes)."
