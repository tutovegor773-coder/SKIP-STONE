#!/usr/bin/env bash
# Build the two Godot 4.8 iOS plugin variants for a physical arm64 device.
set -euo pipefail
cd "$(dirname "$0")/.."
project="$PWD"
plugin="$project/plugins/skip_haptics"
output="$project/ios/plugins/SkipHaptics"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$work"
curl --fail --location --retry 4 --output engine.tar.gz \
    https://codeload.github.com/godotengine/godot/tar.gz/refs/tags/4.8-stable
echo '74132e9628bb6ca0875109f10db5ac919b7e458b35d532f09e26a3194146021d  engine.tar.gz' | shasum -a 256 -c -
tar -xzf engine.tar.gz
cd godot-4.8-stable
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library \
    -target arm64-apple-ios15.0 -sdk "$sdk" -module-name SkipFeedback \
    -emit-object -O -o Feedback.o -emit-objc-header-path SkipFeedback-Swift.h "$plugin/Feedback.swift"
grep -q 'SSFeedback' SkipFeedback-Swift.h
cp "$plugin/SkipBridge.mm" .
# Add one target to a fresh, disposable upstream source checkout. Use Godot's
# exact ABI flags, object suffix and header generators for each template.
cat >> SConstruct <<'PY'

bridge = env.Clone()
bridge.Append(CCFLAGS=["-fmodules", "-fcxx-modules"])
bridge_obj = bridge.Object("SkipBridge.mm")
bridge.Depends(bridge_obj, ["#core/disabled_classes.gen.h", "#core/version_generated.gen.h"])
bridge.Alias("skip_bridge", bridge_obj)
with open("skip_object_path", "w", encoding="utf-8") as destination:
    destination.write(bridge_obj[0].abspath)
PY
for variant in debug release; do
    scons -j3 platform=ios arch=arm64 target="template_$variant" accesskit=no skip_bridge
    lib="SkipHaptics.$variant.a"
    xcrun --sdk iphoneos libtool -static -o "$lib" "$(cat skip_object_path)" Feedback.o
    xcrun lipo -verify_arch arm64 "$lib"
    xcrun nm -U "$lib" > symbols.txt
    grep -q initialize_skip_haptics symbols.txt
    grep -q SSFeedback symbols.txt
done
mkdir -p "$output"
cp SkipHaptics.debug.a SkipHaptics.release.a "$plugin/SkipHaptics.gdip" "$output/"
