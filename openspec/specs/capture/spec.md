# capture Specification

## Purpose
Taking a still picture of part of the screen from global shortcuts or the menu bar: an area, a window, the whole screen, with a timer, as text or as a code, or pinned on top.

## Requirements

### Requirement: Capture modes
The app SHALL capture an area (⇧⌘2, Space switches to picking a window), a window with its shadow (⇧⌘6) and the whole screen under the mouse (⇧⌘0), from global shortcuts and from the menu bar menu.

#### Scenario: Area capture
- **WHEN** the user presses ⇧⌘2 and drags over part of the screen
- **THEN** that area is captured at the display's full resolution

#### Scenario: Capture cancelled
- **WHEN** the user presses Esc while choosing an area or a window
- **THEN** nothing is captured and nothing is copied

### Requirement: Delivery of a capture
Every still capture SHALL be copied to the clipboard as an image, added to the capture history and opened in the editor.

#### Scenario: After a capture
- **WHEN** a capture finishes
- **THEN** the clipboard holds the picture, the history holds a new entry and the editor opens with the picture

#### Scenario: Nothing to mark
- **WHEN** the editor opens after a capture and the user presses Esc
- **THEN** the editor closes and the picture stays on the clipboard

### Requirement: Capture with a timer
The menu SHALL offer captures after a 3, 5 or 10 second countdown that is shown on screen.

#### Scenario: Timer
- **WHEN** the user chooses Capture with Timer, 5 seconds
- **THEN** a countdown is shown and the screen is captured when it reaches zero

### Requirement: Text and codes from the screen
Capture Text (⇧⌘7) SHALL copy the text recognised in an area, in English and Ukrainian; Read QR Code (⇧⌘1) SHALL copy the payload of a QR code or barcode found in an area.

#### Scenario: Text copied
- **WHEN** the user selects an area with text using ⇧⌘7
- **THEN** the recognised text is on the clipboard and a confirmation is shown

#### Scenario: No code found
- **WHEN** the selected area holds no readable code
- **THEN** the user is told that no code was found and the clipboard is unchanged

### Requirement: Pinned captures
Capture and Pin (⇧⌘8) SHALL show the captured picture in a borderless window that floats above all other windows until it is closed.

#### Scenario: Pin
- **WHEN** the user captures with ⇧⌘8
- **THEN** the picture stays on top of other windows and can be moved, copied or closed

### Requirement: Shortcut conflicts
The app SHALL tell the user which of its shortcuts are taken by another app at launch.

#### Scenario: Taken shortcut
- **WHEN** another app already owns ⇧⌘2 at launch
- **THEN** a message names ⇧⌘2 as taken and the other shortcuts still work
