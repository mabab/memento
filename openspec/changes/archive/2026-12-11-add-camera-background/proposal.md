## Why

People record walkthroughs from home and from busy offices. The camera bubble showed the room as it is, so a messy room or a colleague walking past ended up in a video meant for a client or the team.

## What Changes

- The camera bubble can blur the room behind the person, or replace it with one of the app's gradients or a picture the user picks.
- The choice sits in the menu next to the recording switches, under Background, together with the camera and microphone; it is remembered between recordings.
- The person is found in each frame on the Mac itself with Vision; no frame leaves the Mac.

## Capabilities

### New Capabilities

### Modified Capabilities

- `screen-recording`: the camera bubble gets a background choice.

## Impact

- `Sources/Recording/CameraEffects.swift` (new): the background choice, the effect and the frame receiver.
- `Sources/Recording/CameraBubble.swift`: a video data output next to the preview, and a layer for the changed frames.
- `Sources/Recording/Recorder+Controls.swift`: the Background section of the menu.
- `Sources/Common/Localization.swift`: the new strings in Ukrainian.
