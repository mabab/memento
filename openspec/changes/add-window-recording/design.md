## Context

Recording already handles the whole screen and an area: a ScreenCaptureKit stream of the display without Memento's windows except the camera bubble, cropped by `sourceRect` for an area.

## Goals / Non-Goals

**Goals:**
- Pick a window the way the system screenshot does: hover to light it up, click to pick.
- Keep the camera bubble and the app's own menus and sheets in the video.

**Non-Goals:**
- Following a window that is moved during the recording.
- Recording a window that is hidden behind others in another space or minimised.

## Decisions

- **Own picker over the system content picker.** `SCContentSharingPicker` returns a filter for the window alone, which leaves the camera bubble out, since the bubble is another app's window. The overlay lists windows with `CGWindowListCopyWindowInfo` (layer 0, other apps, front to back) and needs no extra permission to light them up.
- **Display filter that includes the app, not a single-window filter.** `SCContentFilter(display:including:exceptingWindows:)` with the picked app and Memento, excepting every Memento window but the bubble. The app's menus, sheets and popovers are separate windows and stay in the video; other apps vanish from it even when on top.
- **The window's place is the area.** The recording is the part of the screen where the window was when picked, on the screen that holds most of it, so the existing area code (border, panel placement, `sourceRect`, size) is reused.

## Risks / Trade-offs

- [The window is moved during the recording] → it leaves the frame; the dashed border shows where the frame is.
- [The app has other windows over the same place] → they are in the video too, since they are the same app.
- [The window closes before the countdown ends] → the recording does not start and a toast says the window is no longer open.
- [Window titles need Screen Recording permission] → without it the overlay shows the app name or the window size.
