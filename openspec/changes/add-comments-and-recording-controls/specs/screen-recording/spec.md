# Spec Delta

## MODIFIED Requirements

### Requirement: Start a recording
Record Screen (⌥⇧⌘0) and Record Area (⌥⇧⌘2) SHALL show a setup panel where the camera, the microphone and the system sound can be switched on or off; each switch SHALL show plainly whether it is on (a filled light circle) or off (a dim, struck-through icon) and name its state in a tooltip. The panel SHALL offer Cancel and a red Start Recording that also answers Return; starting SHALL count down from 3 before recording.

#### Scenario: Record an area
- **WHEN** the user picks an area and presses Start Recording
- **THEN** after a 3-second countdown only that area is recorded and its edge is marked on screen

#### Scenario: Sources at a glance
- **WHEN** the setup panel opens with the camera and microphone on and the system sound off
- **THEN** the camera and microphone switches are filled and the system sound switch is dim and struck through

## ADDED Requirements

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
