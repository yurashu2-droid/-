#!/usr/bin/env bash
# Build a real iPhone arm64 app, then package it as an unsigned IPA for iLoader.
# Requires macOS + Xcode 26 or later (AlarmKit). No Apple ID, certificate or secret is used.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: iOS builds require macOS and Xcode 26+." >&2; exit 2
fi
SDK="$(xcrun --sdk iphoneos --show-sdk-version)"
if (( ${SDK%%.*} < 26 )); then
  echo "ERROR: iOS SDK 26+ is required for AlarmKit. Selected SDK: $SDK" >&2; exit 2
fi
mkdir -p build
xcodebuild -version | tee build/xcode-version.txt
cp Mezame/Resources/scenarios.json Tests/MezameCoreTests/scenarios.json
swift test 2>&1 | tee build/core-tests.log
set -o pipefail
xcodebuild -project MEZAME.xcodeproj -scheme MEZAME -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$ROOT/build/DerivedData" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build 2>&1 | tee build/ios-build.log
APP="$ROOT/build/DerivedData/Build/Products/Release-iphoneos/MEZAME.app"
[[ -s "$APP/MEZAME" ]] || { echo 'ERROR: No executable in app bundle.' >&2; exit 3; }
file "$APP/MEZAME" | tee build/executable-type.txt
grep -q 'Mach-O' build/executable-type.txt || { echo 'ERROR: Executable is not Mach-O.' >&2; exit 3; }
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/Payload"
ditto "$APP" "$STAGE/Payload/MEZAME.app"
find "$STAGE/Payload" -type d -name _CodeSignature -prune -exec rm -rf {} +
find "$STAGE/Payload" -name embedded.mobileprovision -delete
rm -f "$ROOT/build/MEZAME-unsigned.ipa"
(cd "$STAGE" && /usr/bin/zip -q -r -X "$ROOT/build/MEZAME-unsigned.ipa" Payload)
python3 Tools/verify_ipa.py build/MEZAME-unsigned.ipa
shasum -a 256 build/MEZAME-unsigned.ipa | tee build/MEZAME-unsigned.ipa.sha256
printf '\nBuilt: %s\nImport this IPA into iLoader to sign and install it.\n' "$ROOT/build/MEZAME-unsigned.ipa"
