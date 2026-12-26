#!/bin/bash
# Local builds are ad hoc. "release" signs, notarizes and verifies a universal DMG.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="$(plutil -extract CFBundleName raw Resources/Info.plist)"
EXECUTABLE="$(plutil -extract CFBundleExecutable raw Resources/Info.plist)"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"
MODE="${1:-local}"
args=(-c release)
case "$MODE" in
    local|install) ;;
    release)
        export MACOSX_DEPLOYMENT_TARGET=13.0
        args+=(--arch arm64 --arch x86_64 --scratch-path .build/universal)
        : "${APPLE_KEYCHAIN_PROFILE:?Set APPLE_KEYCHAIN_PROFILE to your notarytool profile}"
        IDENTITY="${APPLE_SIGN_IDENTITY:-}"
        if [[ -z "$IDENTITY" ]]; then
            IDENTITY="$(security find-identity -v -p codesigning | awk '/"Developer ID Application:/ {print $2}')"
            if [[ ! "$IDENTITY" =~ ^[[:xdigit:]]{40}$ ]]; then
                echo "Specify one Developer ID Application identity in APPLE_SIGN_IDENTITY." >&2
                exit 1
            fi
        fi
        command -v uvx >/dev/null || { echo "Install uv for the DMG layout tool." >&2; exit 1; }
        xcrun notarytool history --keychain-profile "$APPLE_KEYCHAIN_PROFILE" >/dev/null
        Scripts/test.sh
        ;;
    *) echo "Usage: $0 [install|release]" >&2; exit 2 ;;
esac

swift build "${args[@]}"
BIN_DIR="$(swift build "${args[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/AIWorkLock" "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$APP/Contents/Info.plist"
for locale in Resources/*.lproj; do
    plutil -lint -s "$locale/Localizable.strings"
    mkdir -p "$APP/Contents/Resources/$(basename "$locale")"
    cp "$locale/Localizable.strings" "$APP/Contents/Resources/$(basename "$locale")/"
done
# Keep local source and SDK paths out of the distributed binary.
strip -S "$APP/Contents/MacOS/$EXECUTABLE"

if [[ ! -f "$BUILD_DIR/AppIcon.icns" || Scripts/make_icon.swift -nt "$BUILD_DIR/AppIcon.icns" ]]; then
    rm -rf "$BUILD_DIR/AppIcon.iconset"
    swift Scripts/make_icon.swift "$BUILD_DIR/AppIcon.iconset"
    iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$BUILD_DIR/AppIcon.icns"
fi
cp "$BUILD_DIR/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

if [[ "$MODE" == release ]]; then
    for arch in arm64 x86_64; do lipo "$APP/Contents/MacOS/$EXECUTABLE" -verify_arch "$arch"; done
    codesign --force --sign "$IDENTITY" --options runtime --timestamp "$APP"
    codesign --verify --strict --all-architectures "$APP"
    exec Scripts/release.sh "$IDENTITY"
fi

codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "$MODE" == install ]]; then
    destination="/Applications/$APP_NAME.app"
    if pgrep -x KeepAwake >/dev/null || pgrep -f "/Contents/MacOS/(AI-Awake Lockscreen|$EXECUTABLE)( |$)" >/dev/null; then
        echo "Unlock and quit AI WorkLock before installing a development build." >&2
        exit 1
    fi
    for legacy in "AI-Awake Lockscreen" "Keep Awake"; do
        if [[ -e "/Applications/$legacy.app" ]]; then
            echo "$legacy is installed. Quit it and move the old copy out of Applications before upgrading." >&2
            exit 1
        fi
    done
    if [[ -e "$destination" || -L "$destination" ]]; then
        echo "An app already exists at $destination. Use Finder to replace it if intended." >&2
        exit 1
    fi
    ditto "$APP" "$destination"
    echo "Installed to $destination"
fi
