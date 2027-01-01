#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
swift build --configuration release \
  --sdk "$SDK_PATH" \
  --triple arm64-apple-ios16.0 \
  -Xlinker -install_name \
  -Xlinker "@rpath/BeModBootstrap.framework/BeModBootstrap" \
  --product BeModBootstrap

PRODUCT="$(find .build -type f -name 'libBeModBootstrap.dylib' -print -quit)"
if [[ -z "$PRODUCT" ]]; then
  echo "BeModBootstrap dynamic library was not produced." >&2
  exit 1
fi

OUT="${1:-$ROOT/artifacts}"
FRAMEWORK="$OUT/BeModBootstrap.framework"
rm -rf "$FRAMEWORK"
mkdir -p "$FRAMEWORK/Headers" "$FRAMEWORK/Modules"

cp "$PRODUCT" "$FRAMEWORK/BeModBootstrap"
cp Sources/BeModBootstrapEntry/include/BeModBootstrapEntry.h "$FRAMEWORK/Headers/BeModBootstrapEntry.h"

cat > "$FRAMEWORK/Modules/module.modulemap" <<'MODULEMAP'
framework module BeModBootstrap {
  umbrella header "BeModBootstrapEntry.h"
  export *
  module * { export * }
}
MODULEMAP

cat > "$FRAMEWORK/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>BeModBootstrap</string>
  <key>CFBundleIdentifier</key><string>dev.bemod.bootstrap</string>
  <key>CFBundleName</key><string>BeModBootstrap</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>MinimumOSVersion</key><string>16.0</string>
  <key>SupportedPlatform</key><string>ios</string>
</dict>
</plist>
PLIST

ACTUAL_ID="$(xcrun --sdk iphoneos otool -D "$FRAMEWORK/BeModBootstrap" | tail -n 1 | tr -d '\r')"\nEXPECTED_ID="@rpath/BeModBootstrap.framework/BeModBootstrap"\nif [[ "$ACTUAL_ID" != "$EXPECTED_ID" ]]; then\n  echo "Unexpected framework install name: $ACTUAL_ID" >&2\n  exit 1\nfi

file "$FRAMEWORK/BeModBootstrap"
xcrun lipo -info "$FRAMEWORK/BeModBootstrap"
xcrun --sdk iphoneos otool -L "$FRAMEWORK/BeModBootstrap"
xcrun nm -gU "$FRAMEWORK/BeModBootstrap" | grep -E '_BeModBootstrap(Initialize|GetStatus|GetVersion|LinkAnchor)$'
