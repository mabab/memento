## MODIFIED Requirements

### Requirement: Thumbnail card
After a recording the app SHALL show a card in the bottom-left corner of the screen under the mouse; at most 4 cards are shown, newest at the bottom. A still capture SHALL NOT show a card, as it opens in the editor.

#### Scenario: Fifth capture
- **WHEN** four cards are shown and a fifth recording finishes
- **THEN** the oldest card goes away and the new one appears at the bottom

#### Scenario: Still capture
- **WHEN** an area capture finishes
- **THEN** no card appears and the editor opens

### Requirement: Card actions
On hover a video card SHALL offer Copy file, Show in Finder, Share, Copy a link and Move to Trash; clicking it SHALL play the video, and it SHALL be draggable into other apps as a file.

#### Scenario: Drag into a chat
- **WHEN** the user drags a card into a chat app
- **THEN** the chat receives the video as a file
