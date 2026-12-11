## 1. Background effect

- [x] 1.1 `CameraBackground` with original, blur, gradient and picture, remembered in user defaults
- [x] 1.2 `BackgroundEffect`: Vision matte, softened edge, blend over the blurred frame, a gradient or a picture filling the frame
- [x] 1.3 `FrameSink` processes frames on its own queue and hands finished images to the main thread
- [x] 1.4 Run the effect offline on a 1280×720 frame: every mode returns a frame of the same size, about 13 ms each

## 2. Camera bubble and panel

- [x] 2.1 The bubble adds a video data output at 1280×720 and a mirrored layer for changed frames; the preview stays until the first one is ready
- [x] 2.2 Background section in the recording menu: As it is, Blur, Replace with the gradients and a picture; choosing one turns the camera on
- [x] 2.3 Ukrainian translations for the new strings

## 3. Sources split by feature

- [x] 3.1 Split `Sources/main.swift` into folders by feature and the canvas, editor and recorder into extensions; no line of code lost
- [x] 3.2 `build.sh` compiles every file in `Sources` as one module with whole-module optimisation
- [x] 3.3 The earlier canvas and comment tests pass on the split sources
- [x] 3.4 README and the OpenSpec context describe the folders

## 4. Live checks

- [ ] 4.1 With the camera on, try each background while moving; the video shows the same as the bubble
- [ ] 4.2 Pick a picture, record, move the picture away, start a new recording: the bubble falls back to the original background
