# Memento

A small, fast, native screenshot and screen recording app for macOS that lives in the menu bar. No accounts, no subscriptions, no nags. The interface speaks English and Ukrainian.

Named after the film where the hero keeps his memory in Polaroids.

## Download

Get `Memento-<version>.zip` from [Releases](../../releases), unzip it and move `Memento.app` to Applications.

Requires a Mac with Apple Silicon and macOS 26 or later.

The app is not notarized by Apple, so the first launch needs one extra step:

1. Open `Memento.app`. macOS says it cannot verify the developer; close the dialog.
2. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Memento.

Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Memento.app`

On first use macOS asks for the permissions a feature needs: **Screen Recording** for scrolling capture and video, **Accessibility** for automatic scrolling, **Camera** and **Microphone** for recording yourself.

## What it does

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

Every capture is copied to the clipboard and shows a thumbnail in the corner: click it to edit, drag it into any app, or copy, save, pin or share it from its buttons. Recent captures stay in the menu and open again with their annotations still editable.

**Edit**

Arrows, boxes, text in three styles, highlighter that snaps to a line of text, numbered steps, spotlight, blur, crop, a pixel ruler and a colour picker. Everything stays editable: select, move, resize, recolour, undo. One click hides emails, card numbers, IP addresses, phone numbers and API keys found in the picture. Put the screenshot on a gradient background with padding and rounded corners for slides, or add another screenshot below or to the right.

**Record**

| Shortcut | |
|---|---|
| ⌥⇧⌘0 | Record the screen |
| ⌥⇧⌘2 | Record an area |

Your camera floats in a round bubble that is recorded with the screen, together with your voice and, if you like, the system sound. The video is saved as MP4 in `Movies/Memento`; drag its thumbnail straight into Slack or Telegram.

## Build from source

Needs the Xcode command line tools with Swift 6.

```sh
./build.sh            # build and install into ~/Applications, signed with your own certificate
./build.sh --release  # build and pack build/Memento-<version>.zip, signed ad-hoc
```

The whole app is one file, `Sources/main.swift`.

---

**Українською.** Memento — швидка нативна програма для скріншотів і запису екрана на macOS: область, вікно, екран, довгий знімок із автопрокручуванням, розпізнавання тексту й QR, редактор з позначками, приховування чутливих даних, фон для слайдів, запис екрана з камерою. Інтерфейс англійською та українською, мова перемикається в меню. Завантаження — у [Releases](../../releases); при першому запуску відкрийте **Системні параметри → Приватність і безпека → Усе одно відкрити**.
