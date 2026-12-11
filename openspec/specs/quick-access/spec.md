# quick-access Specification

## Purpose
A thumbnail card after every capture or recording, so the result can be used straight away without opening an editor or a folder.

## Requirements

### Requirement: Thumbnail card
After a capture or a recording the app SHALL show a card in the bottom-left corner of the screen under the mouse; at most 4 cards are shown, newest at the bottom.

#### Scenario: Fifth capture
- **WHEN** four cards are shown and a fifth capture finishes
- **THEN** the oldest card goes away and the new one appears at the bottom

### Requirement: Card actions
On hover a picture card SHALL offer Copy, Save, Pin, Share and Edit, and a video card Copy file, Show in Finder, Share and Move to Trash; clicking a picture card SHALL open it in the editor, clicking a video card SHALL play it, and a card SHALL be draggable into other apps as a file.

#### Scenario: Drag into a chat
- **WHEN** the user drags a card into a chat app
- **THEN** the chat receives the picture or video as a file

### Requirement: Cards go away on their own
A picture card SHALL hide after 10 seconds and a video card after 20 seconds unless the mouse is over it.

#### Scenario: Hover keeps the card
- **WHEN** the mouse stays over a card
- **THEN** the card stays until the mouse leaves it
