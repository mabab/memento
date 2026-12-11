# Memento: free screenshot and screen recording app for macOS

![Memento: screenshot, annotation and screen recording app for macOS](docs/hero.png)

[![Download for macOS](https://img.shields.io/github/v/release/mabab/memento?label=Download%20for%20macOS&color=7F5AF0)](https://github.com/mabab/memento/releases/latest)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-black)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-black)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)

A small, fast, native screenshot and screen recording app for macOS that lives in the menu bar. No accounts, no subscriptions, no nags. The interface speaks English and Ukrainian.

A free, open source alternative to Shottr, CleanShot X and Loom for everyday use:

- **Screenshots**: area, window, full screen and a timer
- **Scrolling screenshots**: scrolls a long page by itself, down or sideways, and stitches one tall image
- **Annotate screenshots**: arrows, boxes, text, highlighter, numbered steps, spotlight, blur, crop
- **Hide sensitive data**: finds and covers emails, card numbers, IP addresses, phone numbers and API keys
- **OCR**: copy text from any part of the screen, in English and Ukrainian
- **QR code and barcode reader**
- **Screen recorder with a webcam bubble**: the whole screen, an area or one window, with microphone and system sound, saved as MP4
- **Pin screenshots** on top of all windows, beautify them on a gradient background, combine several into one

Named after the film where the hero keeps his memory in Polaroids.

## Download

Get `Memento-<version>.dmg` from [Releases](../../releases), open it and drag Memento into Applications. Then start it from Applications, Launchpad or Spotlight: it lives in the menu bar, not in the Dock.

Requires a Mac with Apple Silicon and macOS 26 or later.

The app is not notarized by Apple, so the first launch needs one extra step:

1. Open `Memento.app`. macOS says it cannot verify the developer; close the dialog.
2. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Memento.

Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Memento.app`

On first use macOS asks for the permissions a feature needs: **Screen Recording** for scrolling capture and video, **Accessibility** for automatic scrolling, **Camera** and **Microphone** for recording yourself.

## What it does

![The menu bar menu and the thumbnail after a capture](docs/menu.png)

**Capture**

| Shortcut | |
|---|---|
| ⇧⌘2 | Area (press Space to pick a window) |
| ⇧⌘6 | Window, with its shadow |
| ⇧⌘0 | Whole screen under the mouse |
| ⇧⌘9 | Scrolling capture: scrolls the page by itself and stitches it into one long picture. Esc stops |
| ⌥⇧⌘9 | Scrolling capture sideways |
| ⇧⌘7 | Copy text from an area (OCR, English and Ukrainian) |
| ⇧⌘8 | Capture and pin on top of all windows |
| ⇧⌘1 | Read a QR code or barcode |
| menu | Capture with a 3, 5 or 10 second timer |

Every capture is copied to the clipboard and opens straight in the editor, where you can mark it up, copy, save, pin or share it, or copy a link to it in your own Dropbox or Google Drive (see [Cloud links](#cloud-links)); Esc closes it. Recent captures stay in the menu and open again with their annotations still editable.

**Edit**

![The editor](docs/editor.png)

Arrows, boxes with a comment on their corner (type right after drawing a box, double-click to edit), text in three styles, highlighter that snaps to a line of text, numbered steps, spotlight, blur, crop, a pixel ruler and a colour picker. Everything stays editable: select, move, resize, recolour, undo. One click hides emails, card numbers, IP addresses, phone numbers and API keys found in the picture. Put the screenshot on a gradient background with padding and rounded corners for slides, or add another screenshot below or to the right.

![An annotated screenshot on a background](docs/annotate.png)

![Sensitive data hidden with one click](docs/redact.png)

**Record**

| Shortcut | |
|---|---|
| ⌥⇧⌘0 | Record the screen |
| ⌥⇧⌘2 | Record an area |
| ⌥⇧⌘6 | Record a window |

Your camera floats in a round bubble that is recorded with the screen, together with your voice and, if you like, the system sound. The room behind you can be blurred or replaced with a gradient or your own picture; the camera can wear sunglasses, a mustache, a top hat, a crown or cat ears that follow your head, hide your face with blur or pixels, and take a colour look such as mono, noir, warm, faded or comic. The camera effects run on your Mac; nothing is uploaded unless you copy a link. The video is saved as MP4 in `Movies/Memento`; drag its thumbnail straight into Slack or Telegram, or copy a link to it.

**Cloud links**

The link button in the editor and on a video's thumbnail uploads the capture or the video to your own Dropbox or Google Drive and copies a link to it. Pick a **short link**, whose file Memento deletes after an hour, a day or 7 days while it runs, or a **long link** that stays. Links can open for anyone who has them, or only for your organization (a Google Workspace account or a Dropbox team plan). Memento has no server and ships no keys: each person creates their own app once and pastes its keys in **Cloud Links…** in the menu, where the same steps are written out. The keys stay in the Keychain on your Mac.

- **Dropbox.** In the [App Console](https://www.dropbox.com/developers/apps) create an app with Scoped access and App folder. On Permissions tick `files.content.write`, `sharing.read` and `sharing.write` and press Submit; on Settings add the redirect URI `http://localhost:53135/memento`. Paste the App key and press Connect. Files go to `Apps/<your app name>`.
- **Google Drive.** In [Google Cloud Console](https://console.cloud.google.com/) create a project and enable the Google Drive API. In Google Auth Platform set up the consent screen for External users and add yourself as a test user, then under Clients create an OAuth client of the Desktop app type. Paste its Client ID and Client secret and press Connect. Files go to a `Memento` folder in My Drive; Memento sees only the files it made. While the client is in Testing, Google asks to connect again after 7 days.

## Build from source

Needs the Xcode command line tools with Swift 6.

```sh
./build.sh            # build and install into ~/Applications, signed with your own certificate
./build.sh --release  # build and pack build/Memento-<version>.dmg, signed ad-hoc (needs uv for dmgbuild)
```

Written in Swift with AppKit, ScreenCaptureKit, Vision, Core Image and AVFoundation; no dependencies. The sources are one Swift module, split into folders by what the app does:

| Folder | What is in it |
|---|---|
| `Sources/App` | The entry point, the menu bar app and its menus, global hotkeys |
| `Sources/Capture` | Area, window and screen capture; picking an area; scrolling capture and the stitcher |
| `Sources/Editor` | The editor window and toolbar, the canvas (split by drawing, geometry, mouse, keys, text and output), marks and the background panel |
| `Sources/Recording` | Screen recording, its control panel, the camera bubble, camera and microphone choice, background, face effects and colour looks |
| `Sources/History` | Recent captures and the thumbnail left in the corner after a recording |
| `Sources/Recognition` | Text recognition, QR codes and hiding private text |
| `Sources/Share` | Pinned pictures and the Share menu |
| `Sources/Cloud` | Signing in to Dropbox and Google Drive, uploads, links and the Cloud Links window |
| `Sources/Common` | Translations, clipboard, files, Keychain, toasts and small AppKit helpers |

The pictures in `docs/` show mabab, a made-up smart home service connected to Home Assistant; every name, address, token and phone number on it is fake.

## License

[MIT](LICENSE)

---

**Українською.** Memento — безкоштовна швидка нативна програма для скріншотів і запису екрана на macOS: область, вікно, екран, довгий знімок із автопрокручуванням, розпізнавання тексту й QR, редактор з позначками, приховування чутливих даних, фон для слайдів, запис екрана з камерою. Інтерфейс англійською та українською, мова перемикається в меню. Завантаження — `.dmg` у [Releases](../../releases): відкрийте його й перетягніть Memento в Applications; при першому запуску відкрийте **Системні параметри → Приватність і безпека → Усе одно відкрити**.
