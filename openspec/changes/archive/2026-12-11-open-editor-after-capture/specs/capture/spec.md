## MODIFIED Requirements

### Requirement: Delivery of a capture
Every still capture SHALL be copied to the clipboard as an image, added to the capture history and opened in the editor.

#### Scenario: After a capture
- **WHEN** a capture finishes
- **THEN** the clipboard holds the picture, the history holds a new entry and the editor opens with the picture

#### Scenario: Nothing to mark
- **WHEN** the editor opens after a capture and the user presses Esc
- **THEN** the editor closes and the picture stays on the clipboard
