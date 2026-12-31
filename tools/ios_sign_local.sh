#!/usr/bin/env bash
# Use only on a trusted Mac signed into Xcode. Does not publish to App Store Connect.
set -euo pipefail
: "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID to your Apple team ID}"
: "${APPLE_BUNDLE_ID:?Set APPLE_BUNDLE_ID to your registered bundle identifier}"
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ && "$APPLE_TEAM_ID" != UNSIGNED00 ]]
[[ "$APPLE_BUNDLE_ID" =~ ^[A-Za-z0-9.-]+$ && "$APPLE_BUNDLE_ID" == *.* ]]
cd "${1:?Pass the directory containing SkipStone.xcodeproj}"
test -f SkipStone.xcodeproj/project.pbxproj
out="$(mktemp -d "$PWD/LocalSign.XXXXXXXX")"
cat > "$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>method</key><string>release-testing</string>
  <key>destination</key><string>export</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
plutil -lint "$out/ExportOptions.plist"
xcodebuild -project SkipStone.xcodeproj -scheme SkipStone -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$out/SkipStone.xcarchive" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$APPLE_TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$APPLE_BUNDLE_ID" CODE_SIGN_STYLE=Automatic \
  CODE_SIGN_IDENTITY='Apple Development' archive
xcodebuild -exportArchive -archivePath "$out/SkipStone.xcarchive" \
  -exportPath "$out/Distribution" -exportOptionsPlist "$out/ExportOptions.plist" \
  -allowProvisioningUpdates
ipas=("$out"/Distribution/*.ipa)
test "${#ipas[@]}" -eq 1
test -s "${ipas[0]}"
ditto -x -k "${ipas[0]}" "$out/inspect"
apps=("$out"/inspect/Payload/*.app)
test "${#apps[@]}" -eq 1
test -s "${apps[0]}/embedded.mobileprovision"
codesign --verify --deep --strict "${apps[0]}"
printf 'Signed IPA for registered devices: %s\n' "${ipas[0]}"
