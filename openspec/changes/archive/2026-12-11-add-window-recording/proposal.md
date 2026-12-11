## Why

A walkthrough of one app is easier to follow without the rest of the desktop: notifications, a chat window on top or a messy desktop end up in a screen or area recording.

## What Changes

- New Record Window (⌥⇧⌘6) in the menu: the window under the mouse lights up, a click picks it, Esc cancels.
- The recording covers the place of the picked window and shows only that app's windows, its menus, sheets and popovers included, and the camera bubble; other apps' windows are left out even when they are on top.
- The same setup panel, countdown, camera, microphone, sound and background as for the screen and an area.

## Capabilities

### New Capabilities

### Modified Capabilities

- `screen-recording`: recording one window.

## Impact

- `Sources/Capture/WindowPicker.swift` (new): the window list from the window server and the overlay that picks one.
- `Sources/Recording/Recorder.swift`, `Recorder+Capture.swift`: a target of screen, area or window; for a window, a content filter that includes the app and the bubble.
- `Sources/App/AppDelegate.swift`: the menu item and the global shortcut.
- `Sources/Common/Localization.swift`: the new strings in Ukrainian.
