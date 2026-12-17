#!/bin/bash
# Archive MemoryVerse and upload it to TestFlight.
#
#   ios/Tools/testflight.sh
#
# Needs ios/Local.xcconfig with DEVELOPMENT_TEAM, and the Apple ID signed in to Xcode (Settings > Accounts).
# Signing and upload use that account, so no API key is needed.
set -euo pipefail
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
AUTH=(-allowProvisioningUpdates)
xcodebuild -project MemoryVerse.xcodeproj -scheme MemoryVerse -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$OUT/MemoryVerse.xcarchive" CURRENT_PROJECT_VERSION="$BUILD" "${AUTH[@]}" archive
xcodebuild -exportArchive -archivePath "$OUT/MemoryVerse.xcarchive" -exportOptionsPlist "$OUT/ExportOptions.plist" \
  -exportPath "$OUT/export" "${AUTH[@]}"
echo "Uploaded build $BUILD. It appears in App Store Connect > TestFlight after processing (usually 5-15 minutes)."
