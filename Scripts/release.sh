#!/bin/bash
# Called by build.sh release with a signed .app in build/.
set -euo pipefail
cd "$(dirname "$0")/.."

identity="${1:?Use ./build.sh release}"
profile="${APPLE_KEYCHAIN_PROFILE:?Set APPLE_KEYCHAIN_PROFILE}"
appName="$(plutil -extract CFBundleName raw Resources/Info.plist)"
app="build/$appName.app"
executable="$(plutil -extract CFBundleExecutable raw "$app/Contents/Info.plist")"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
name="AI-Awake-Lockscreen-$version-universal.dmg"
work="$(mktemp -d "$PWD/build/release-$version.XXXXXX")"
dmg="$work/$name"
echo "Release staging and notary logs in $work"

notarize() {
    local archive="$1" target="$2" label="$3" id status
    echo "Submitting $label to Apple"
    xcrun notarytool submit "$archive" --keychain-profile "$profile" --output-format json >"$work/$label-submit.json"
    id="$(plutil -extract id raw "$work/$label-submit.json")"
    echo "$label submission $id"
    xcrun notarytool wait "$id" --timeout 45m --keychain-profile "$profile" --output-format json >"$work/$label-result.json"
    status="$(plutil -extract status raw "$work/$label-result.json")"
    echo "$label notarization $status"
    xcrun notarytool log "$id" --keychain-profile "$profile" >"$work/$label-log.json"
    if [[ "$status" != Accepted ]]; then
        cat "$work/$label-log.json" >&2
        exit 1
    fi
    xcrun stapler staple "$target"
    xcrun stapler validate "$target"
}

verify_app() {
    local bundle="$1"
    for arch in arm64 x86_64; do lipo "$bundle/Contents/MacOS/$executable" -verify_arch "$arch"; done
    codesign --verify --strict --all-architectures --verbose=2 "$bundle"
    xcrun stapler validate "$bundle"
    spctl --assess --type execute -vv "$bundle"
    if command -v syspolicy_check >/dev/null; then syspolicy_check distribution "$bundle"; fi
}

codesign -dvv "$app" 2>&1 | grep '^Authority=Developer ID Application:'
if ! xcrun stapler validate -q "$app" 2>/dev/null; then
    ditto -c -k --keepParent "$app" "$work/AI-Awake-Lockscreen.zip"
    notarize "$work/AI-Awake-Lockscreen.zip" "$app" app
fi
verify_app "$app"

swift Scripts/make_installer.swift
uvx --from dmgbuild==1.6.7 dmgbuild -s Scripts/dmg.py "$appName" "$dmg"
codesign --force --sign "$identity" --timestamp --identifier com.local.KeepAwake.dmg "$dmg"
notarize "$dmg" "$dmg" dmg
codesign --verify --strict --verbose=2 "$dmg"
spctl --assess --type open --context context:primary-signature -vv "$dmg"
hdiutil verify "$dmg" >/dev/null

# Verify the actual drag-and-drop payload and an installed copy without touching /Applications.
mkdir "$work/mounted" "$work/installed"
hdiutil attach -readonly -nobrowse -mountpoint "$work/mounted" "$dmg" >/dev/null
trap 'hdiutil detach "$work/mounted" >/dev/null' EXIT
[[ "$(readlink "$work/mounted/Applications")" == /Applications ]]
verify_app "$work/mounted/$appName.app"
ditto "$work/mounted/$appName.app" "$work/installed/$appName.app"
hdiutil detach "$work/mounted" >/dev/null
trap - EXIT
verify_app "$work/installed/$appName.app"
cmp "$app/Contents/MacOS/$executable" "$work/installed/$appName.app/Contents/MacOS/$executable"

mkdir -p release
mv "$dmg" "release/$name"
(cd release && shasum -a 256 "$name" >"$name.sha256" && shasum -a 256 -c "$name.sha256")
echo "Verified release/$name"
