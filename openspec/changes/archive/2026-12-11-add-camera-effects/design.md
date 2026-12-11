## Context

`CameraEffect` (formerly the background effect) already gets every camera frame on its own queue and draws with Core Image.

## Goals / Non-Goals

**Goals:**
- Stickers that sit on the face and follow it, and a reliable way to hide the face, at 30 fps.
- Colour looks with no extra cost worth measuring.

**Non-Goals:**
- 3D masks that wrap the face: Macs have no depth camera for face tracking.
- Downloadable or user-made stickers.

## Decisions

- **Vision face landmarks in the same request handler as the person segmentation.** Pupils, or the centre of each eye, give the eye line: its length scales the sticker and its angle turns it. The nose and the upper lip place the mustache; headwear goes a set number of eye distances above the eyes, along the face.
- **Easing between frames.** With one face, each new reading moves the sticker 55 % of the way, which removes the shake without a visible lag; a face missed for up to 0.4 s keeps its sticker.
- **Stickers drawn as vectors**, not emoji or bitmaps: they look the same at any bubble size and add no assets.
- **Order: background, colour, face.** The colour look applies to the person and the background alike; stickers and the face cover go on last so they keep their own colours and always cover the face.
- **No processing when nothing is chosen.** `CameraEffect` is nil when the background is as it is, the colour is none and the face is none, and the plain preview shows.

## Risks / Trade-offs

- [Side views and poor light lose the face] → the sticker stays for 0.4 s, then disappears until the face is found again; hiding the face is therefore not a guarantee for someone turning away.
- [All effects together] → measured at about 20 ms per 1280×720 frame, within 33 ms for 30 fps.
- [Tested offline on a drawn face only] → live checks are in the tasks.
