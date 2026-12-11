# annotations Specification

## Purpose
The marks drawn over a capture. They stay separate objects until export, so they can be selected, moved, resized, recoloured and restyled at any time.

## Requirements

### Requirement: Mark tools
The editor SHALL offer select (V), arrow (A), box (R), text (T), highlighter (H), numbered steps (N), spotlight (S), blur (B), crop (C), pixel ruler (M) and colour picker (I), with a choice of colours and of mark size.

#### Scenario: Tool by key
- **WHEN** the user presses R with no text being typed
- **THEN** the box tool is selected

### Requirement: Marks stay editable
Every mark SHALL be selectable, movable, resizable by its handles and recolourable until the picture is exported, and deletable with the Delete key.

#### Scenario: Recolour
- **WHEN** the user selects an arrow and picks blue
- **THEN** that arrow turns blue

### Requirement: Text
Text SHALL be typed straight onto the picture in one of three styles (plain with a shadow, outlined, on a coloured plate); double-clicking a text SHALL edit it; Esc SHALL drop the edit.

#### Scenario: Edit a text
- **WHEN** the user double-clicks a text, changes it and presses Return
- **THEN** the text shows the new words in the same place and style

### Requirement: Highlighter fits text
A highlighter stroke drawn along a line of text SHALL snap to that line's height.

#### Scenario: Highlight a line
- **WHEN** the user drags the highlighter roughly along a line of text
- **THEN** the highlight covers exactly that line

### Requirement: Numbered steps
Each click with the numbered steps tool SHALL place the next number, starting at 1, numbered in the order the steps were placed.

#### Scenario: Three steps
- **WHEN** the user clicks three times
- **THEN** circles 1, 2 and 3 appear where the user clicked

### Requirement: Spotlight, blur, ruler and picker
Spotlight SHALL dim everything outside its rectangles; blur SHALL pixelate its area; the ruler SHALL show a distance in pixels and snap to edges; the picker SHALL copy the colour under the click as a hex code.

#### Scenario: Picker
- **WHEN** the user clicks a red pixel with the picker
- **THEN** its hex code such as #FF3B30 is on the clipboard

### Requirement: Comments on boxes
A box SHALL be able to carry a one-line comment on a plate of the box's colour at its top-left corner, under the box when there is no room above it and inside it when there is no room below either. The comment SHALL move, resize, recolour, undo and save with its box.

#### Scenario: Box at the top edge
- **WHEN** a box with a comment touches the top of the picture
- **THEN** the plate is shown under the box

#### Scenario: Reopened from history
- **WHEN** a capture with commented boxes is opened again from Recent Captures
- **THEN** the comments are there and still editable

### Requirement: Typing a box comment
The comment field SHALL open as soon as a box is drawn. Return or a click elsewhere SHALL keep what was typed; Esc, or a click elsewhere with nothing typed, SHALL leave the box without a comment; double-clicking the box or its plate SHALL edit the comment. Opening a comment and closing it unchanged SHALL add no undo step.

#### Scenario: Comment typed after drawing
- **WHEN** the user draws a box, types "Wrong padding" and presses Return
- **THEN** the box shows "Wrong padding" on a plate at its top-left corner

#### Scenario: Box without a comment
- **WHEN** the user draws a box and clicks elsewhere without typing
- **THEN** the box has no plate

#### Scenario: Edit and undo
- **WHEN** the user double-clicks a box, changes its comment, then presses ⌘Z
- **THEN** the old comment comes back, and a second ⌘Z removes the box

### Requirement: Captions on numbered steps
A numbered step SHALL be able to carry a one-line caption on a plate of the step's colour to the right of its circle, or to its left when there is no room on the right. The caption field SHALL open as soon as a step is placed; the next click SHALL place the next step whether or not a caption was typed, and double-clicking a step or its caption SHALL edit the caption.

#### Scenario: Steps with and without captions
- **WHEN** the user places step 1 and types "Open settings", then places step 2 without typing
- **THEN** step 1 shows its caption and step 2 shows only its number

#### Scenario: Step at the right edge
- **WHEN** a step with a caption is near the right edge of the picture
- **THEN** the caption is shown to the left of the circle

### Requirement: Typing is not interrupted
A field for a text, a comment or a caption SHALL stay open while the user types and SHALL close only when the user commits it, drops it, or starts another action in the editor.

#### Scenario: Pause while typing
- **WHEN** the user draws a box and waits several seconds before typing
- **THEN** the comment field is still open and takes the typed text

#### Scenario: Share while typing
- **WHEN** the user types a comment and clicks Share before pressing Return
- **THEN** the shared picture has the comment as typed, and the field stays open

#### Scenario: Colour while typing
- **WHEN** the user types a comment and picks another colour
- **THEN** the box and its plate take the colour, the field stays open with the text, and ⌘Z brings back the old colour with the comment as typed

#### Scenario: Window closed while typing
- **WHEN** the user closes the editor while typing a comment
- **THEN** the comment is saved, and the capture opens again from Recent Captures with it

#### Scenario: Undo while typing
- **WHEN** the user draws a box and presses ⌘Z while its comment field is open
- **THEN** the field closes and the box is removed

### Requirement: Keys before a comment is typed
While the comment field that opened by itself after drawing a box or placing a step is still empty, Return SHALL copy the picture and close the editor, Esc SHALL close the editor, and ⌘C SHALL copy the picture, as when no field is open. Letter and digit keys SHALL type the comment.

#### Scenario: Return right after drawing
- **WHEN** the user draws a box and presses Return without typing
- **THEN** the picture with the box is copied and the editor closes

#### Scenario: Letter right after drawing
- **WHEN** the user draws a box and presses A
- **THEN** "a" is typed into the comment, and the tool stays the same
