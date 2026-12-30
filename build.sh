#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/LinkPick.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
mkdir "$stage/LinkPick.iconset"
xcrun swift packaging/Icon.swift "$stage/LinkPick.iconset"
iconutil -c icns "$stage/LinkPick.iconset" -o "$app/Contents/Resources/LinkPick.icns"
arches=("$(uname -m)")
if [[ "${1:-}" == "--dmg" || "${1:-}" == "--universal" ]]; then
    arches=(arm64 x86_64)
fi
binaries=()
for arch in "${arches[@]}"; do
    xcrun swiftc -swift-version 6 -warnings-as-errors -target "$arch-apple-macosx14.0" -O \
        Routing.swift App.swift Views.swift -o "$stage/LinkPick-$arch"
    binaries+=("$stage/LinkPick-$arch")
done
xcrun lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/LinkPick"
codesign --options runtime -fs - "$app"
codesign --verify --strict "$app"
mkdir -p dist
ditto -c -k --keepParent "$app" dist/LinkPick.zip
if [[ "${1:-}" == "--install" ]]; then
    ditto "$app" "$HOME/Applications/LinkPick.app"
    codesign --verify --strict "$HOME/Applications/LinkPick.app"
fi
if [[ "${1:-}" == "--dmg" ]]; then
    mkdir "$stage/image"
    ditto "$app" "$stage/image/LinkPick.app"
    ln -s /Applications "$stage/image/Applications"
    version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
    dmg="LinkPick-$version.dmg"
    hdiutil create -ov -volname LinkPick -fs HFS+ -format UDZO -srcfolder "$stage/image" "dist/$dmg"
    hdiutil verify "dist/$dmg"
    (cd dist && shasum -a 256 "$dmg" > "$dmg.sha256")
fi
