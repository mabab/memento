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
