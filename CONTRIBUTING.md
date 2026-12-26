# Contributing to AI-Awake Lockscreen

AI-Awake Lockscreen is a SwiftUI and AppKit menu bar app. Its deployment target is macOS 13. Use a current Mac with Swift 6 and Xcode 16 or later, or equivalent Apple Command Line Tools with Swift Testing. There are no third-party runtime dependencies.

## Build and test

```sh
git clone https://github.com/jason-jm/AI-Awake-Lockscreen.git
cd AI-Awake-Lockscreen
./Scripts/test.sh
./build.sh
open "build/AI-Awake Lockscreen.app"
```

The development build uses an ad hoc signature. Keep only one copy running. A local build shares the preference domain of the distributed app but has a different signing identity. Use a separate test account for development if you use the release build daily. Changes in signing identity can require new input permissions or Keychain approval. The optional `./build.sh install` command refuses to overwrite an existing installation.

Tests cover language matching, translations, date formatting, input opt-in and timing, power management, password changes, rate limiting, lock recovery, sleep scheduling and daylight saving time. The tests use mock input, cover windows and sleep callbacks. They never put the test Mac to sleep or send real keystrokes.

## Upgrade compatibility

The app was originally called Keep Awake. Preserve the bundle ID `com.local.KeepAwake`, signing identity and Keychain service `com.local.KeepAwake.application-lock` across releases. These identifiers preserve preferences and the password verifier.

## Translations and screenshots

Each language has a UTF-8 `Resources/<language>.lproj/Localizable.strings` file. Start with the English keys and translate complete phrases. Keep the numbered placeholders, reordering them when needed. Add the language code and native display name to `AppLanguage` in `Localization.swift`. Run the tests and review the compact menu, sleep editor, password editor and cover in both light and dark appearances.

```sh
./Scripts/snapshots.sh
```

The script renders offscreen views with disposable preferences. It produces previews under `build/snapshots` and refreshes the localized images under `docs/images`. Write a matching readme and add it to every language selector.

## Before submitting

Keep changes focused and add regression tests. Check the app on a Mac you can safely interrupt. Test multiple displays, sleep and wake, an incorrect and correct App Lock password, and an upgrade that preserves settings. Avoid including personal logs, signing identities, Keychain data or sensitive screenshots in an issue.

## Distributing a signed release

Use a Developer ID Application identity and an existing notarytool Keychain profile. Install `uv` for the pinned DMG layout utility. On a machine with multiple Developer ID Application identities, set `APPLE_SIGN_IDENTITY` to the desired identity fingerprint. Never commit certificates, passwords, team credentials or profile data.

1. Bump both version fields in `Resources/Info.plist`. Build from a clean checkout of the intended commit.
2. Run `APPLE_KEYCHAIN_PROFILE=your-local-profile ./build.sh release`. This runs tests, creates both architectures, signs with the hardened runtime, notarizes and staples the app and disk image, and checks a mounted and copied app.
3. Review the notary logs under `build/release-*`. Verify the signed app on an independent Mac where possible. Verify the checksum with `cd release && shasum -a 256 -c AI-Awake-Lockscreen-1.5.0-universal.dmg.sha256`, substituting the release number.
4. Tag the tested commit. For the stable GitHub download URL, publish the verified image as `AI-Awake-Lockscreen-universal.dmg` with a matching `AI-Awake-Lockscreen-universal.dmg.sha256` file. For backward compatibility, also attach an identical copy and checksum under the original names `Keep-Awake-universal.dmg` and `Keep-Awake-universal.dmg.sha256`. Verify the public download against the original SHA-256 after publishing.

See [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) for account and signing requirements.
