# screen-recording Specification

## Purpose
Recording the screen or an area with the user's own camera, voice and the system sound, for short walkthrough videos.

## Requirements

### Requirement: Start a recording
Record Screen (⌥⇧⌘0) and Record Area (⌥⇧⌘2) SHALL show a setup panel where the camera, the microphone and the system sound can be switched on or off; each switch SHALL show plainly whether it is on (a filled light circle) or off (a dim, struck-through icon) and name its state in a tooltip. The panel SHALL offer Cancel and a red Start Recording that also answers Return; starting SHALL count down from 3 before recording.

#### Scenario: Record an area
- **WHEN** the user picks an area and presses Start Recording
- **THEN** after a 3-second countdown only that area is recorded and its edge is marked on screen

#### Scenario: Sources at a glance
- **WHEN** the setup panel opens with the camera and microphone on and the system sound off
- **THEN** the camera and microphone switches are filled and the system sound switch is dim and struck through

### Requirement: Camera bubble
With the camera on, the user's camera SHALL be shown mirrored in a round bubble that can be moved and resized and that is part of the recording.

#### Scenario: Bubble in the video
- **WHEN** the user records with the camera on
- **THEN** the video shows the bubble where it was on screen

### Requirement: Recording output
A recording SHALL be saved as an MP4 in Movies/Memento with the longer side at most 2560 pixels, mouse clicks shown, and the app's own controls left out; it SHALL then be offered as a video card.

#### Scenario: Stop
- **WHEN** the user presses Stop
- **THEN** the video is saved and a card with its poster frame and length appears

#### Scenario: Discard
- **WHEN** the user presses the trash button while recording
- **THEN** nothing is saved

### Requirement: Permissions
When the camera or microphone permission is missing, the app SHALL say so and record without that source instead of failing.

#### Scenario: No microphone permission
- **WHEN** microphone access is denied and the user starts recording
- **THEN** the user is asked to allow it in System Settings and the recording starts without the microphone

### Requirement: Choosing the camera and microphone
The setup panel SHALL offer a menu that lists the available cameras (built-in, external and iPhone) and microphones, marks the ones in use, and switches to the one the user picks; choosing a device SHALL turn its source on, show a new camera in the bubble at once, and be remembered for later recordings. A remembered device that is no longer connected SHALL be replaced by the system default.

#### Scenario: Pick an external camera
- **WHEN** the user picks an external camera in the device menu
- **THEN** the bubble shows that camera and the next recording uses it as well

#### Scenario: Remembered device unplugged
- **WHEN** the remembered microphone is unplugged and the user records
- **THEN** the recording uses the system default microphone

#### Scenario: No camera connected
- **WHEN** no camera is connected
- **THEN** the camera section of the menu says that none was found

### Requirement: Camera background
The camera bubble SHALL be able to show the room behind the person as it is, blurred, or replaced with one of the app's gradients or a picture the user picks. The choice SHALL be made with the Effects button on the recording panel before the recording starts, SHALL turn the camera on, SHALL be remembered between recordings, and the frames SHALL be processed on the Mac only.

#### Scenario: Blurred background
- **WHEN** the user picks Background, then Blur, and starts a recording
- **THEN** the bubble and the video show the person sharp and the room behind them blurred

#### Scenario: Picture behind the person
- **WHEN** the user picks Replace, then Choose a Picture…, and selects a photo
- **THEN** the bubble shows the person over the photo, and the next recording starts with the same photo

#### Scenario: Picture no longer there
- **WHEN** the picture chosen earlier was moved or deleted
- **THEN** the bubble shows the room as it is

#### Scenario: Back to the room as it is
- **WHEN** the user picks As it is
- **THEN** the bubble shows the plain camera image with no processing

### Requirement: Record a window
Record Window (⌥⇧⌘6) SHALL light up the window under the mouse and pick it on a click, Esc cancelling. The video SHALL cover the place of the picked window and show only that app's windows, with its menus, sheets and popovers, and the camera bubble; other apps' windows SHALL be left out even when on top. The setup panel, countdown and sources SHALL work as for the screen and an area.

#### Scenario: Another window on top
- **WHEN** the user records a browser window while a chat window lies over part of it
- **THEN** the video shows the browser and the camera bubble, without the chat window

#### Scenario: The app's menu
- **WHEN** the user opens a menu of the recorded app during the recording
- **THEN** the menu is in the video

#### Scenario: Window closed before the start
- **WHEN** the picked window is closed during the countdown
- **THEN** the recording does not start and a message says the window is no longer open

#### Scenario: Cancel picking
- **WHEN** the user presses Esc while picking a window
- **THEN** nothing is recorded and the previous app comes back to the front

### Requirement: Camera face effects
The camera bubble SHALL be able to put a sticker on every face it finds (sunglasses, a mustache, a top hat, a crown or cat ears) that follows the head as it moves and tilts, or to hide every face with blur or big pixels. The choice SHALL be made with the Effects button on the recording panel, under Face, SHALL turn the camera on, and SHALL be remembered between recordings.

#### Scenario: Sunglasses follow the head
- **WHEN** the user presses Effects on the recording panel, picks Face, Sunglasses and tilts their head
- **THEN** the sunglasses stay on the eyes and tilt with the head

#### Scenario: Face hidden
- **WHEN** the user picks Blur the Face and starts a recording
- **THEN** the face is blurred in the bubble and in the video, and the hands and the background are not

### Requirement: Camera colour looks
The camera bubble SHALL be able to show its picture in a colour look: mono, noir, warm, faded or comic. The look SHALL apply to the person and the background alike, SHALL be chosen with the Effects button, under Colour, and SHALL be remembered between recordings.

#### Scenario: Mono with a blurred background
- **WHEN** the user picks Blur as the background and Mono as the colour
- **THEN** the bubble shows the person sharp and the blurred room, both in black and white

#### Scenario: Nothing chosen
- **WHEN** the background is as it is, and the face and the colour are None
- **THEN** the bubble shows the plain camera picture with no processing
