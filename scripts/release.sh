#!/bin/sh
# Builds Fua.app in Release, packs it into build/Fua-<version>.dmg, and with --publish
# creates the GitHub release v<version> with the DMG attached. The version is MARKETING_VERSION
# in project.yml: bump it before publishing a new release.
set -eu
cd "$(dirname "$0")/.."

version=$(sed -n 's/^ *MARKETING_VERSION: "\(.*\)".*/\1/p' project.yml)
[ -n "$version" ] || { echo "MARKETING_VERSION not found in project.yml" >&2; exit 1; }
dmg="build/Fua-$version.dmg"

xcodegen -q
xcodebuild -project PhotosOrganizer.xcodeproj -scheme PhotosOrganizer -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/release -quiet build
app=build/release/Build/Products/Release/Fua.app
codesign --verify --strict "$app"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "Fua $version" -srcfolder "$stage" -ov -format UDZO "$dmg"
echo "Built $dmg"

if [ "${1:-}" = "--publish" ]; then
  gh release create "v$version" "$dmg" --title "Fua $version" --notes-file scripts/release-notes.md
fi
