#!/usr/bin/env bash
# Requires the exact 4.8-stable editor + iOS template and the compiled plugin.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
"$godot" --version | grep -F '4.8.stable.official.6b1d9928d'
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
test -s ios/plugins/SkipHaptics/SkipHaptics.release.a
mkdir -p builds
dest="$(mktemp -d "$PWD/builds/ios.XXXXXXXX")"
"$godot" --headless --path . --import
"$godot" --headless --path . --export-release iOS "$dest/SkipStone.ipa"
project="$dest/SkipStone.xcodeproj"
python3 tools/ios_validate.py "$dest" --native
# A real device build with no certificate, profile or physical target.
xcodebuild -project "$project" -scheme SkipStone -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$dest/Derived" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY='' \
    DEVELOPMENT_TEAM='' ARCHS=arm64 ONLY_ACTIVE_ARCH=NO build
app="$dest/Derived/Build/Products/Release-iphoneos/SkipStone.app"
test -x "$app/SkipStone"
cmp "$dest/SkipStone.pck" "$app/SkipStone.pck"
plutil -lint "$app/Info.plist"
plutil -lint "$app/PrivacyInfo.xcprivacy"
xcrun lipo "$app/SkipStone" -verify_arch arm64
xcrun otool -L "$app/SkipStone" > "$dest/linked-libraries.txt"
grep -F 'CoreHaptics.framework' "$dest/linked-libraries.txt"
mkdir "$dest/Payload"
ditto --noextattr --norsrc "$app" "$dest/Payload/SkipStone.app"
(cd "$dest" && /usr/bin/zip -qry SkipStone.ipa Payload)
python3 tools/ios_check_ipa.py "$dest/SkipStone.ipa" "$dest/SkipStone.pck"
shasum -a 256 "$dest/SkipStone.ipa"
printf 'IPA for local signing in %s\n' "$dest"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "directory=$dest" >> "$GITHUB_OUTPUT"
fi
