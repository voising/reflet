#!/bin/sh
# Builds a notarized Reflet.zip and publishes it as a GitHub release.
# Usage: Tools/release.sh [--no-publish]
# Needs a "Developer ID Application" certificate and notarytool credentials saved as
# the "reflet" profile (xcrun notarytool store-credentials reflet).
set -eu
cd "$(dirname "$0")/.."

VERSION=$(sed -n 's/.*MARKETING_VERSION: "\(.*\)"/\1/p' project.yml)
OUT=build/release
APP=$OUT/Build/Products/Release/Reflet.app
ZIP=$OUT/Reflet-$VERSION.zip

xcodegen generate -q
rm -rf "$OUT"
xcodebuild -project Reflet.xcodeproj -scheme Reflet -configuration Release -derivedDataPath "$OUT" \
  -destination 'generic/platform=macOS' \
  CODE_SIGN_IDENTITY="Developer ID Application" CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  OTHER_CODE_SIGN_FLAGS=--timestamp -quiet build

codesign --verify --strict --deep "$APP"
ditto -c -k --keepParent "$APP" "$ZIP"

if [ "${1:-}" = "--no-publish" ] && ! xcrun notarytool history --keychain-profile reflet >/dev/null 2>&1; then
  echo "Signed, not notarized: $ZIP"
  exit 0
fi

xcrun notarytool submit "$ZIP" --keychain-profile reflet --wait
xcrun stapler staple "$APP"
spctl --assess --type execute "$APP"
rm "$ZIP" && ditto -c -k --keepParent "$APP" "$ZIP"
[ "${1:-}" = "--no-publish" ] && { echo "Notarized: $ZIP"; exit 0; }

git tag -a "v$VERSION" -m "Reflet $VERSION"
git push origin "v$VERSION"
gh release create "v$VERSION" "$ZIP" --title "Reflet $VERSION" --notes "Download **Reflet-$VERSION.zip**, unzip, and drag Reflet to Applications. macOS 15 or later. Signed and notarized by Apple."
