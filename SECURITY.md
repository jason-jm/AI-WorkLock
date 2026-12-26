# Security and privacy

AI-Awake Lockscreen provides a local convenience screen for a desk at home or in a trusted environment. App Lock uses full-screen windows in the current login session. A force quit, crash, restart or another privileged process can remove the cover. Other software may still capture the screen or interact with the session. Use macOS Lock Screen to protect sensitive data or an unattended computer in a public place.

- The app makes no network requests, collects no analytics and needs no account.
- App Lock uses a separate password. Do not enter your Mac login password. The local Keychain holds a random salt and a PBKDF2-HMAC-SHA256 verifier. Passwords are not sent to a server or logged. The password stays local to the Mac.
- Settings and sleep plans use local preferences. System logs can include action type, counts, permission state and power-management errors.
- Simulated input is optional. It can require powerful macOS accessibility privileges. Leave it off unless you need it. Avoid function keys with system or app shortcuts. The app does not change device-management policies.
- If you forget the App Lock password, quit the app and use Keychain Access to remove only its item for the service `com.local.KeepAwake.application-lock`. Set a fresh App Lock password after reopening. This is another reason to treat the cover as a convenience feature.
- To uninstall, unlock the cover, turn off opening at login, quit the app and remove it from Applications. You can revoke optional input access in System Settings and remove the separate App Lock item in Keychain Access. Removing the app alone may leave local preferences and that item behind.

Report vulnerabilities privately through [GitHub security advisories](https://github.com/jason-jm/AI-Awake-Lockscreen/security/advisories/new). Please omit passwords, sensitive data and personal screenshots.
