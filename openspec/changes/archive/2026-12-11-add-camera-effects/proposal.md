## Why

A recording with a camera feels more alive with a bit of play, and some people want to show their gestures without showing their face. The camera bubble already processes every frame for the background, so face effects and colour looks fit the same path.

## What Changes

- Face stickers that follow the head: sunglasses, a mustache, a top hat, a crown and cat ears, placed by the eyes, nose and lips and turning with the head.
- Hiding the face: a soft oval of blur or of big pixels over every face in the frame.
- Colour looks for the whole camera picture: mono, noir, warm, faded and comic.
- Both are behind an Effects button on the recording panel, together with Background, and are remembered between recordings. The arrow button next to it keeps only the camera and the microphone.

## Capabilities

### New Capabilities

### Modified Capabilities

- `screen-recording`: face effects and colour looks for the camera bubble.

## Impact

- `Sources/Recording/CameraEffects.swift`: `CameraFilter`, `FaceEffect`, face tracking, and `CameraEffect` applying background, colour and face in that order.
- `Sources/Recording/Stickers.swift` (new): the stickers, drawn as vectors.
- `Sources/Recording/CameraBubble.swift`, `Recorder+Controls.swift`: the effects menu and refreshing the bubble.
- `Sources/Common/Localization.swift`: the new strings in Ukrainian.
