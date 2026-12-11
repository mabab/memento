## 1. Picking a window

- [x] 1.1 `WindowPicker.onScreenWindows`: ordinary windows of other apps, front to back, frames in Cocoa coordinates
- [x] 1.2 Overlay on every screen that lights up the window under the mouse with its title; click picks, Esc cancels
- [x] 1.3 Check offline that the listed frames lie on the screens and the hover finds the front window

## 2. Recording

- [x] 2.1 `Recorder.toggle` takes a target of screen, area or window
- [x] 2.2 For a window: the area is the window's part on the screen that holds most of it; the filter includes the app and Memento, excepting Memento's windows but the bubble
- [x] 2.3 Toast when the window has closed before the recording starts
- [x] 2.4 Record Window in the menu with ⌥⇧⌘6, Ukrainian strings, README shortcut and feature list

## 3. Live checks

- [ ] 3.1 Record a browser window with another app's window on top: only the browser and the bubble are in the video
- [ ] 3.2 Open a menu and a dialog of the recorded app during the recording: both are in the video
- [ ] 3.3 A window across two screens records the part on the screen that holds most of it
