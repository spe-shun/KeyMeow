# KeyMeow

[简体中文](README.zh-CN.md)

KeyMeow shows the keys you press on screen during presentations, tutorials, and recordings on macOS. A shortcut such as ⌘ K appears on a single keycap. If you tap the same key repeatedly, the keycaps stack up to three deep and a number in the upper-right corner shows the full count.

![Porcelain Yellow keycaps showing shortcuts and four taps of the right arrow key](docs/media/hero.gif)

## Getting started

Download KeyMeow 0.1.0 for macOS 13 or later. [Apple Silicon (M series)](https://github.com/spe-shun/KeyMeow/releases/download/v0.1.0/KeyMeow-0.1.0-arm64.dmg) · [Intel](https://github.com/spe-shun/KeyMeow/releases/download/v0.1.0/KeyMeow-0.1.0-x86_64.dmg)

1. Open the downloaded DMG, drag `KeyMeow.app` to **Applications**, then open KeyMeow from Applications.
2. To preview the overlay, click the cat icon in the menu bar and choose **Preview Keystrokes**. The preview works before you grant permission.
3. To show your own keystrokes, choose **Allow Input Monitoring…**. On first launch, KeyMeow opens **System Settings → Privacy & Security → Input Monitoring** if it needs permission. If KeyMeow is already listed, turn on its switch. Otherwise, drag KeyMeow from the bottom of the window up into the list and turn it on. You can also add the app with **+**. Reopen KeyMeow if macOS asks.

## Themes

Choose a theme from the cat menu under **Theme**.

- **Porcelain Yellow** is the default. The most recent keycap uses the warm yellow of the app icon, and earlier keys appear in dark brown.
- **Liquid Glass** uses the system glass material on macOS 26 and later, and a system blur on earlier versions.
- **Classic Mac** uses native macOS buttons and follows the system’s light or dark appearance.

![The same shortcut sequence in Porcelain Yellow, Liquid Glass, and Classic Mac](docs/media/styles.png)

## Display and language

By default, the overlay shows the last four key groups at the bottom center of the screen. Each group stays on screen for three seconds from its first press. Use the menu to adjust the position, number of groups, duration, and opacity. Clicks pass through the overlay. On multiple displays, it follows the pointer. With Reduce Motion enabled, keycaps fade in and out in place.

Under **Settings… → Language**, choose **Follow System**, English, Simplified Chinese, Traditional Chinese, or Japanese. English is the fallback. Select **Apply and Reopen** to use a new language. Settings also shows the project description and app version.

## Keys and privacy

KeyMeow displays letters, shortcuts, modifiers, arrow keys, F1–F20, and media keys delivered by macOS. Keystroke history stays in memory. KeyMeow clears the overlay when it detects Secure Input. Choose **Pause Showing Keystrokes** to stop monitoring.

## Build from source

With Xcode 26 or later installed, run these commands from the repository root.

```sh
./build.sh
open build/KeyMeow.app
```
