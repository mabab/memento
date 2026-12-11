## ADDED Requirements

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
