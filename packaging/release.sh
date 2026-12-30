#!/bin/bash
set -euo pipefail
umask 022
cd "$(dirname "$0")/.."
mode=${1:-}
[[ "$mode" == --check || "$mode" == --sign ]] || exit 2
: "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID}"
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || exit 2
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
archive="$stage/LinkPick.xcarchive"
apps="$archive/Products/Applications"
mkdir -p "$apps"
ditto -xk dist/LinkPick.zip "$apps"
app="$apps/LinkPick.app"
python3 - "$archive" <<'PY'
import datetime, os, pathlib, plistlib, re, sys
archive = pathlib.Path(sys.argv[1])
info = plistlib.loads((archive / 'Products/Applications/LinkPick.app/Contents/Info.plist').read_bytes())
fields = ['CFBundleIdentifier', 'CFBundleVersion', 'CFBundleShortVersionString']
props = {k: info[k] for k in fields}
if props['CFBundleIdentifier'] != 'io.github.nguyendon.LinkPick' or props != {k: plistlib.loads(pathlib.Path('Info.plist').read_bytes())[k] for k in fields}:
    sys.exit('Unexpected bundle or stale build')
if not re.fullmatch(r'[0-9]+\.[0-9]+(?:\.[0-9]+)?', props['CFBundleShortVersionString']):
    sys.exit('Invalid version')
team = os.environ['APPLE_TEAM_ID']
props.update(ApplicationPath='Applications/LinkPick.app', Team=team, Architectures=['arm64','x86_64'])
metadata = dict(ArchiveVersion=2, Name='LinkPick', SchemeName='LinkPick', ApplicationProperties=props,
                CreationDate=datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None))
(archive / 'Info.plist').write_bytes(plistlib.dumps(metadata))
options = dict(method='developer-id', destination='export', teamID=team, signingStyle='automatic')
(archive.parent / 'export.plist').write_bytes(plistlib.dumps(options))
PY

verify() {
    codesign --verify --strict --deep --all-architectures "$1"
    for arch in arm64 x86_64; do
        details=$(codesign -dvvv --arch "$arch" "$1" 2>&1)
        grep -Eq 'flags=.*[(,]runtime[,)]' <<< "$details"
        if [[ "$mode" == --sign ]]; then
            grep -Fq 'Authority=Developer ID Application:' <<< "$details"
            grep -Fxq "TeamIdentifier=$APPLE_TEAM_ID" <<< "$details"
            grep -q '^Timestamp=' <<< "$details"
        fi
    done
    if [[ "$mode" == --sign ]]; then
        xcrun stapler validate "$1"
        spctl --assess --type execute -vv "$1"
    fi
}

if [[ "$mode" == --sign ]]; then
    : "${ASC_KEY_ID:?Missing ASC_KEY_ID}" "${ASC_ISSUER_ID:?Missing ASC_ISSUER_ID}" "${ASC_PRIVATE_KEY:?Missing ASC_PRIVATE_KEY}"
    key="$stage/key.p8"
    (umask 077; printf '%s\n' "$ASC_PRIVATE_KEY" > "$key")
    unset ASC_PRIVATE_KEY
    xcodebuild -exportArchive -archivePath "$archive" -exportPath "$stage/signed" \
        -exportOptionsPlist "$stage/export.plist" -allowProvisioningUpdates \
        -authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
    app="$stage/signed/LinkPick.app"
    ditto -c -k --keepParent "$app" "$stage/submission.zip"
    xcrun notarytool submit "$stage/submission.zip" --key "$key" --key-id "$ASC_KEY_ID" \
        --issuer "$ASC_ISSUER_ID" --wait --timeout 35m --output-format json > "$stage/result.json"
    rm "$key"
    cat "$stage/result.json"
    [[ "$(plutil -extract status raw "$stage/result.json")" == Accepted ]]
    xcrun stapler staple "$app"
fi

verify "$app"
mkdir "$stage/image"
ditto "$app" "$stage/image/LinkPick.app"
ln -s /Applications "$stage/image/Applications"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
dmg="LinkPick-$version.dmg"
hdiutil create -volname LinkPick -fs HFS+ -format UDZO -srcfolder "$stage/image" "$stage/$dmg"
hdiutil verify "$stage/$dmg"
mkdir "$stage/mount"
hdiutil attach -readonly -nobrowse -mountpoint "$stage/mount" "$stage/$dmg"
trap 'hdiutil detach "$stage/mount" && rm -rf "$stage"' EXIT
verify "$stage/mount/LinkPick.app"
[[ "$(readlink "$stage/mount/Applications")" == /Applications ]]
if [[ "$mode" == --sign ]]; then
    cp "$stage/$dmg" "dist/$dmg"
    (cd dist && shasum -a 256 "$dmg" > "$dmg.sha256")
fi
