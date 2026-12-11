# capture-history Specification

## Purpose
Recent captures kept on disk with their annotations, so a capture can be opened again and edited further.

## Requirements

### Requirement: Recent captures
The app SHALL keep the 40 most recent captures, each with its picture and annotations, and list them under Recent Captures in the menu bar menu.

#### Scenario: Forty-first capture
- **WHEN** a 41st capture is taken
- **THEN** the oldest entry is removed

### Requirement: Annotations stay editable
Closing the editor or quitting the app SHALL save the annotations of a capture as editable marks, and opening the capture from Recent Captures SHALL restore them as they were left.

#### Scenario: Reopen
- **WHEN** the user annotates a capture, closes the editor and opens it again from Recent Captures
- **THEN** every mark, the crop and the background are back and can still be moved, recoloured or deleted

### Requirement: History stays on the Mac
History SHALL be stored only in the user's Application Support folder and SHALL be removable from the menu.

#### Scenario: Clear
- **WHEN** the user clears the history
- **THEN** the stored captures are deleted and the list is empty
