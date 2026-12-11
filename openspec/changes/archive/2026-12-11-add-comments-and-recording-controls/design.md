# Design

## Context

Everything lives in `Sources/main.swift`. A mark is a value with a tool, two points, a colour, a size, a style and a `text` field that only text marks used so far; marks are saved as JSON in the capture history. Text is typed in an `NSTextField` placed on the canvas and turned into a mark on commit.

## Goals / Non-Goals

**Goals:**
- Comments and captions that behave like part of their box or step: one mark, one undo step, one selection.
- No change to the saved format.

**Non-Goals:**
- Multi-line comments, comments on other mark types, a separate comment list or export of comments as text.
- Changing devices while recording.

## Decisions

- **Comment = `Mark.text` of a box or step.** The field already exists and is already saved, so 1.1 history opens unchanged and no migration is needed. A separate "comment" mark linked to its box was rejected: moving, deleting and undoing two marks together would need links between marks.
- **Plate geometry is computed, not stored.** The plate's place follows from the box or step and the picture's edges each time it is drawn, so it follows moves, resizes, crops and backgrounds without bookkeeping.
- **One field for text, comments and captions.** The existing text field gains a "comment target" (the index of the box or step); commit writes the text into that mark, Esc restores the old text, and an edit of an existing comment records one undo step that Esc removes again.
- **The field opens after the mouse is released,** as the text tool already does, so the click that finishes the box cannot take the field's focus.
- **Sharing never closes a field.** AppKit asks the share toolbar item for its items whenever it validates the toolbar, after almost every event. Rendering there committed the open field (the "closes within 0.3 s" bug) and wrote a PNG each time. The item now returns a cached file keyed by the edit state, the picture and the text being typed, and draws a preview that puts the typed text in without closing the field. While a field is open, the checks after key events reuse the last file, so typing does not render a picture per key; the next mouse event, the click on Share included, draws the text in.
- **A toolbar change keeps the comment.** Colour and size changes commit an open comment before recording their undo step, then open its field again, so undo never records a box with its comment blanked. Undo, Esc and closing the window drop or save an open field before they touch the marks.
- **Toolbar visibility priorities** (`.user` for Save, Copy, Share; `.high` for tools, colours, undo; `.low` for style, combine, recognise, pin) instead of a custom toolbar or a larger minimum window width, which would not help on small screens.
- **Panel controls are custom capsule and round buttons in an Auto Layout pill.** The stock segmented control could not show on and off clearly on a dark HUD. Buttons report zero alignment insets so their round layers match the size given by constraints.
- **Devices are chosen by unique ID** from discovery sessions for built-in, external and Continuity cameras and for microphones, remembered in user defaults, and resolved at use time with the system default as fallback.

## Risks / Trade-offs

- [The field index can point at another mark if marks change while a field is open] → every editor action commits the field first; commit and discard check that the index is still valid.
- [Share files stay in the temporary folder while the app runs] → each editor writes into its own folder, and the folder of an earlier run is removed at launch; files of the current run stay, since AirDrop or Mail may still be reading one.
- [The click on Share is told apart from typing by the current event] → if AppKit ever asks for items during a key event at the moment of the click, the file shared is the one drawn before the last keys; an untested path, checked live in task 5.11.
- [Device names in the menu come from the system and may be long] → the menu shows them as is; the panel itself does not show the name.

## Migration Plan

None: the saved format is unchanged. Rollback is reinstalling 1.1; comments then stay in the saved state but are not shown.
