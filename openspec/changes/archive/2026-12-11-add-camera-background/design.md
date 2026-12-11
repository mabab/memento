## Context

The camera bubble is an ordinary window recorded together with the screen. Until now it showed an `AVCaptureVideoPreviewLayer`, which AppKit draws without the app touching the frames.

## Goals / Non-Goals

**Goals:**
- Blur or replace the background in the bubble, smoothly enough for a 30 fps recording on Apple Silicon.
- Keep the plain preview, at no extra cost, when the background is left as it is.

**Non-Goals:**
- Portrait lighting, studio light or other effects macOS already offers in Control Center.
- Changing the background of the screen recording itself.

## Decisions

- **Vision person segmentation at the balanced quality level, Core Image for the blend.** `VNGeneratePersonSegmentationRequest` with a `VNSequenceRequestHandler` gives a matte per frame; `CIBlendWithMask` puts the frame over the blurred frame, a gradient or a picture. Measured at about 13 ms per 1280×720 frame, so a 30 fps camera keeps up. The fast level showed rougher edges; the accurate level is meant for still photos.
- **The bubble always has a video data output; frames are processed only when an effect is on.** The plain preview layer stays visible until the first changed frame is ready, so switching never flashes black, and turning the effect off costs nothing.
- **The camera runs at 1280×720.** The bubble is at most 320 points wide; a smaller frame keeps segmentation light.
- **Mirroring on the layer.** The changed frames are mirrored by the layer's transform, as the preview is, rather than in Core Image.
- **The choice lives with the camera and microphone in one menu** rather than as a fourth switch: it is set once and rarely changed.
- **Sources split by feature.** Alongside this change, `Sources/main.swift` was split into folders by feature, and the canvas, the editor and the recorder into extensions by concern, so the effect has a file of its own.

## Risks / Trade-offs

- [Segmentation quality depends on the light and the camera] → the matte edge is softened slightly; under bad light hair edges flicker. Picking Original turns it off at once.
- [A picture file chosen earlier may be moved or deleted] → the app falls back to the original background, and the menu offers the picture only while it exists.
- [Not checked with a live camera in automated tests] → the effect was run offline on still frames; a live check is in the tasks.
