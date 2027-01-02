#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="${1:-$ROOT/artifacts}"
BUILD="$ROOT/.build/xcode-ios"
# SwiftPM products built by xcodebuild are placed under PackageFrameworks.
FRAMEWORK="$BUILD/Build/Products/Release-iphoneos/PackageFrameworks/BeModBootstrap.framework"
EXPECTED_ID="@rpath/BeModBootstrap.framework/BeModBootstrap"

rm -rf "$OUT/BeModBootstrap.framework" "$BUILD"

# Build the Swift package product through Xcode's iOS platform destination.
# xcodebuild supplies the iPhoneOS SDK, platform metadata and framework install name.
xcodebuild \
  -scheme BeModBootstrap \
  -destination 'generic/platform=iOS' \
  -configuration Release \
  -derivedDataPath "$BUILD" \
  CODE_SIGNING_ALLOWED=NO \
  build

if [[ ! -d "$FRAMEWORK" ]]; then
  echo "Xcode did not produce the expected iOS framework: $FRAMEWORK" >&2
  find "$BUILD/Build/Products" -maxdepth 5 -print 2>/dev/null || true
  exit 1
fi

mkdir -p "$OUT"
ditto "$FRAMEWORK" "$OUT/BeModBootstrap.framework"
FRAMEWORK="$OUT/BeModBootstrap.framework"
BINARY="$FRAMEWORK/BeModBootstrap"

if [[ ! -f "$BINARY" ]]; then
  echo "Framework executable is missing." >&2
  exit 1
fi

ACTUAL_ID="$(xcrun --sdk iphoneos otool -D "$BINARY" | sed -n '2p' | tr -d '\r')"
if [[ "$ACTUAL_ID" != "$EXPECTED_ID" ]]; then
  echo "Unexpected framework install name: '$ACTUAL_ID' (expected '$EXPECTED_ID')" >&2
  exit 1
fi

ARCHS="$(xcrun lipo -archs "$BINARY")"
if [[ "$ARCHS" != "arm64" ]]; then
  echo "Unexpected framework architectures: $ARCHS" >&2
  exit 1
fi

PLATFORM="$(xcrun vtool -show-build "$BINARY")"
if ! grep -q 'platform IOS' <<<"$PLATFORM"; then
  echo "Framework binary is not marked for the iOS platform:" >&2
  printf '%s\n' "$PLATFORM" >&2
  exit 1
fi

for SYMBOL in _BeModBootstrapLinkAnchor _BeModBootstrapInitialize _BeModBootstrapGetStatus _BeModBootstrapGetVersion _BeModAttachOverlayToView _BeModInstallMinecraftUIKitHook; do
  if ! xcrun nm -gU "$BINARY" | grep -q " $SYMBOL$"; then
    echo "Required public symbol missing: $SYMBOL" >&2
    exit 1
  fi
done

echo "Framework install name: $ACTUAL_ID"
echo "Framework architectures: $ARCHS"
printf '%s\n' "$PLATFORM"
file "$BINARY"
xcrun --sdk iphoneos otool -L "$BINARY"
xcrun nm -gU "$BINARY" | grep -E ' _BeModBootstrap(Initialize|GetStatus|GetVersion|LinkAnchor)$'
