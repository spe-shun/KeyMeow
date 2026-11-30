# KeyMeow

[简体中文 · Mac 按键显示指南](README.zh-CN.md)

![Golden Shaded keycaps show the shortcuts to zoom a cat illustration on a simulated Mac desktop. Calico keycaps stack as four right-arrow presses turn the pages.](docs/media/hero.gif)

KeyMeow is a macOS keystroke visualizer for presentations, tutorials, and screencasts. Its on-screen overlay shows each key you press and groups keyboard shortcuts such as ⌘ K on a single keycap. If you tap the same key repeatedly, the keycaps stack up to three deep and a number in the upper-right corner shows the full count.

## Getting started

Download KeyMeow 0.2.1 for macOS 13 or later. [Apple Silicon (M series)](https://github.com/spe-shun/KeyMeow/releases/download/v0.2.1/KeyMeow-0.2.1-arm64.dmg) · [Intel](https://github.com/spe-shun/KeyMeow/releases/download/v0.2.1/KeyMeow-0.2.1-x86_64.dmg)

1. Open the downloaded DMG, drag `KeyMeow.app` to **Applications**, then open KeyMeow from Applications.
2. To preview the overlay, click the cat icon in the menu bar and choose **Preview Keystrokes**. The preview works before you grant permission.
3. To show your own keystrokes, choose **Allow Input Monitoring…**. On first launch, KeyMeow opens **System Settings → Privacy & Security → Input Monitoring** if it needs permission. If KeyMeow is already listed, turn on its switch. Otherwise, drag KeyMeow from the bottom of the window up into the list and turn it on. You can also add the app with **+**. Reopen KeyMeow if macOS asks.

## Themes

Open **Settings… → Theme** to preview the **Standard** and **Cats** collections. You can also switch themes from the menu bar.

- **Standard** includes **Liquid Glass**, which uses the system glass material on macOS 26 and later and a blur on earlier versions. **Apple Light** uses flat gray keys with slightly rounded corners and follows the system’s light or dark appearance. **Apple Black** has a graphite key face and a white legend in either appearance.
- **Cats** includes **Golden Shaded**, the default and the cat in the app icon, plus **Siamese**, **British Blue**, **Ragdoll**, **Maine Coon**, **Calico**, **Leopard Cat**, **American Shorthair**, **Black & White**, and **Siberian Forest**. Each cat widens between the ears to fit a shortcut. Repeated presses fan out behind the left ear, with the count inside the right ear.

![Three standard keycaps above the ten cat themes](docs/media/styles.png)

## Display and language

By default, the overlay shows the last four key groups at the bottom center of the screen. Each group stays on screen for three seconds from its first press. Open **Settings… → Display** to adjust the position, number of groups, and duration. Keycap opacity defaults to 85%. Drag the slider in **Display** or in the **Keycap Opacity** menu to choose 10–100%. It snaps near the marked values. Clicks pass through the overlay. On multiple displays, it follows the pointer. With Reduce Motion enabled, keycaps fade in and out in place.

Under **Settings… → General → Language**, choose **Follow System**, English, Simplified Chinese, Traditional Chinese, or Japanese. English is the fallback. Select **Apply and Reopen** to use a new language. Settings also shows the project description and app version.

## Keys and privacy

Letters, numbers, and punctuation follow the active keyboard layout. KeyMeow also displays modifier keys, editing and navigation keys, F1–F20, the numeric keypad, and the extra keys on ISO and Japanese JIS keyboards. Space and Mac controls such as Mission Control, brightness, and volume appear as symbols, including in shortcuts.

Keystroke history stays in memory. KeyMeow clears the overlay when it detects Secure Input. Choose **Pause Showing Keystrokes** to stop monitoring.

## Build from source

With Xcode 26 or later installed, run these commands from the repository root.

```sh
./build.sh
open build/KeyMeow.app
```
