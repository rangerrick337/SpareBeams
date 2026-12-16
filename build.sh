#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/SpareBeams.app
mkdir -p "$app/Contents/MacOS"
for arch in arm64 x86_64; do
    xcrun swiftc -O -swift-version 5 -target "$arch-apple-macosx13.0" \
        SpareBeams.swift -o "build/SpareBeams-$arch"
done
xcrun lipo -create build/SpareBeams-arm64 build/SpareBeams-x86_64 \
    -output "$app/Contents/MacOS/SpareBeams"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - --options runtime --entitlements SpareBeams.entitlements "$app"
codesign --verify --strict --verbose "$app"
xcrun lipo -verify_arch arm64 x86_64 "$app/Contents/MacOS/SpareBeams"
echo "Built $app"
