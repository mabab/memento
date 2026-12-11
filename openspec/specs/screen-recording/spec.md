# screen-recording Specification

## Purpose
Recording the screen or an area with the user's own camera, voice and the system sound, for short walkthrough videos.

## Requirements

### Requirement: Start a recording
Record Screen (⌥⇧⌘0) and Record Area (⌥⇧⌘2) SHALL show a setup panel where the camera, the microphone and the system sound can be switched on or off; starting SHALL count down from 3 before recording.

#### Scenario: Record an area
- **WHEN** the user picks an area and presses Start Recording
- **THEN** after a 3-second countdown only that area is recorded and its edge is marked on screen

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
