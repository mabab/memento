## ADDED Requirements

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
