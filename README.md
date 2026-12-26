# AI-Awake Lockscreen

**English** · [简体中文](docs/README.zh-Hans.md) · [繁體中文](docs/README.zh-Hant.md) · [日本語](docs/README.ja.md) · [한국어](docs/README.ko.md) · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md) · [Español](docs/README.es.md)

## Lock your screen while AI keeps working.

Step away while your AI assistant writes code or runs tests. AI-Awake Lockscreen prevents your Mac from sleeping and covers every display with a password screen, so kids tapping the keyboard or someone at your desk are less likely to interrupt the job.

**[↓ Download for Mac](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg)** · [SHA-256](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg.sha256) · [All releases](https://github.com/jason-jm/AI-Awake-Lockscreen/releases)

Free and open source · MIT · macOS 13+ · Apple silicon + Intel

![The AI-Awake Lockscreen menu next to the password screen](docs/images/en.jpg)

## Get started

**Upgrading from Keep Awake?** Unlock and quit the old app, then move it out of Applications before installing AI-Awake Lockscreen. Your settings and App Lock password carry over.

1. Open the DMG, drag **AI-Awake Lockscreen** into **Applications**, and launch it. macOS 13 or later, on Apple silicon or Intel.
2. Click the cup in the menu bar. The switch keeps your Mac and display awake. Click the globe to change languages or follow macOS.
3. Start your job and choose **Lock now**. On first use, set a separate App Lock password of at least six characters. Never enter your Mac login password here. Check that every display is covered before leaving.
4. Enter the App Lock password to return. Your previous wake settings resume.

## When should my Mac sleep?

**Auto-pause** lets macOS resume its normal sleep policy. The **Sleep timer** asks the Mac to sleep at a particular date and time, after a countdown, or every day. Keep the app running. While App Lock is on, auto-pause waits and any sleep deadline that passes is skipped.

## What keeps running?

Background AI work, terminal commands, builds and downloads can continue. Tasks that need to see or operate the desktop may pause. Closing the lid, a critical battery level or a device policy can still put the Mac to sleep.

**App Lock deters casual use.** It covers your current session. A force quit, crash or restart removes the cover. Use macOS Lock Screen when you need access control against a determined person.

## Privacy and permissions

No account, analytics or network service. Your password verifier stays in the local Keychain. Keeping awake, scheduling sleep and covering the desktop require no input permissions. **Simulate input** is optional and off on new installs. If enabled and authorized, it can send the chosen function key while locked. Avoid keys assigned to shortcuts.

---

[Build and contribute](CONTRIBUTING.md) · [Security and recovery](SECURITY.md) · [License](LICENSE)
