#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/LinkPick.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
xcrun swiftc -swift-version 6 -warnings-as-errors -target "$(uname -m)-apple-macosx14.0" -O Routing.swift App.swift Views.swift -o "$app/Contents/MacOS/LinkPick"
codesign -fs - "$app"
codesign --verify --strict "$app"
mkdir -p dist
ditto -c -k --keepParent "$app" dist/LinkPick.zip
if [[ "${1:-}" == "--install" ]]; then
    ditto "$app" "$HOME/Applications/LinkPick.app"
    codesign --verify --strict "$HOME/Applications/LinkPick.app"
fi
