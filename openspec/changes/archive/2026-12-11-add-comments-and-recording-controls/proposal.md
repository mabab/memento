# Proposal

## Why

Using Memento day to day showed four gaps. A box around a UI element usually needs a note for whoever fixes it, and numbered steps need a caption, but both had to be typed as separate text marks and moved by hand. The recording setup panel looked broken (its controls sat at the bottom of a tall bar, and on and off looked alike) and always used the system default camera and microphone. In a narrow editor window Save, Share and Copy fell into the toolbar's overflow menu. A field opened for typing closed again within a fraction of a second.

## What Changes

- A box gets an optional comment on a plate at its top-left corner, typed straight after the box is drawn; double-clicking the box or its plate edits it.
- A numbered step gets an optional caption to its right (to its left at the picture's right edge), typed straight after the step is placed; double-clicking edits it.
- A text, comment or caption being typed stays open until the user commits it (Return, a click elsewhere) or drops it (Esc).
- The recording setup panel becomes a compact pill: round switches for camera, microphone and system sound that read clearly as on or off, a device menu, Cancel and a red Start Recording; while recording, the time, a trash button and a red Stop.
- A device menu on the setup panel chooses the camera and the microphone; the choice is remembered and falls back to the system default when the device is gone.
- Save, Copy and Share stay on the editor toolbar at any window width; rarely used buttons go to the overflow menu first.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `annotations`: comments on boxes, captions on numbered steps, and typing that is not interrupted.
- `screen-recording`: clearer on and off sources on the setup panel, and a choice of camera and microphone.
- `editor`: Save, Copy and Share always on the toolbar.

## Impact

- `Sources/main.swift`: the canvas (marks, hit testing, text fields), the editor toolbar and its share item, the recorder's setup panel, the camera bubble and the recording configuration.
- Saved captures: comments and captions use the existing text field of a mark, so history written by 1.1 opens unchanged and history written now opens in 1.1 without the comments.
- New Ukrainian strings for every new label and tooltip.
- `README.md` mentions comments on boxes.
