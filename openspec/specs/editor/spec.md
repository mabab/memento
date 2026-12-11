# editor Specification

## Purpose
The window where a capture is annotated and sent on: a board to zoom and pan the picture, a toolbar with the tools, and the ways out (copy, save, share, pin).

## Requirements

### Requirement: Board
The editor SHALL show the picture zoomed to fit the window on a board around it that can be panned like a whiteboard (drag the empty board, or hold Space) and zoomed with pinch or scroll.

#### Scenario: Open
- **WHEN** a capture opens in the editor
- **THEN** the whole picture is visible and centred

### Requirement: Ways out
The editor SHALL copy the annotated picture and close on Return, copy and stay open on ⌘C, save it to Pictures/Memento on ⌘S, share it through the system share menu (including Slack and Telegram even without their share extensions), and pin it on top.

#### Scenario: Return
- **WHEN** the user presses Return with no text being typed
- **THEN** the annotated picture is on the clipboard and the editor closes

### Requirement: Crop, combine and background
The editor SHALL crop the picture, add another screenshot below or to the right (captured now, pasted, or dropped onto the picture), and place the picture on a gradient background with padding, rounded corners, a shadow and an optional 16:9, 4:3 or 1:1 shape; all of it SHALL be undoable.

#### Scenario: Background for a slide
- **WHEN** the user picks a gradient and 16:9
- **THEN** the picture sits on that gradient in a 16:9 frame and the export includes the background

### Requirement: Undo
Every change to the picture or its marks SHALL be undoable with ⌘Z.

#### Scenario: Undo a crop
- **WHEN** the user crops and presses ⌘Z
- **THEN** the full picture and its marks come back

### Requirement: Main actions always on the toolbar
Save, Copy and Share SHALL stay visible on the editor toolbar at every window width; when the toolbar does not fit, the text style, combine, recognise and pin buttons SHALL move to the overflow menu before any other button.

#### Scenario: Narrow window
- **WHEN** the editor window is made narrower than the toolbar
- **THEN** Save, Copy and Share are still on the toolbar and the rarely used buttons are in the overflow menu
