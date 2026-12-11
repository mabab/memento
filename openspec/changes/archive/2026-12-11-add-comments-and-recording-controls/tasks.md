# Tasks

## 1. Comments and captions

- [x] 1.1 Draw a box's comment plate at its top-left corner (below or inside at the picture's edges) and a step's caption beside its circle; verified by rendering boxes and steps near each edge
- [x] 1.2 Open the field after a box is drawn or a step is placed, commit on Return or a click, drop on Esc, edit on double-click, with one undo step per edit; verified by the offline canvas test (15 checks pass)
- [x] 1.3 Include plates in hit testing and selection bounds so a plate can be clicked and double-clicked; verified by the double-click checks in the canvas test
- [x] 1.4 Add Ukrainian strings for "Comment…" and the new tool tooltips; verified by reading them in the Ukrainian interface
- [x] 1.5 Mention comments on boxes in README.md; verified by reading the Edit section

## 2. Typing is not interrupted

- [x] 2.1 Stop the share toolbar item from rendering on every validation: cache the file by edit state and picture, skip while a field is open; verified by a real event-loop test where the field survives 2 s and takes typed text

## 3. Recording panel and devices

- [x] 3.1 Replace the setup panel with round source switches and capsule buttons centred in a pill; verified by rendering the panel (38×38 switches, centred)
- [x] 3.2 Add the device menu, remember the choice and fall back to the system default; use the choice for the camera bubble and the microphone; verified by listing devices in the test build
- [ ] 3.3 Check the panel and the device menu in the running app with more than one camera or microphone connected

## 4. Toolbar

- [x] 4.1 Give Save, Copy and Share the highest visibility priority and the rarely used buttons the lowest; verified at 1100 pt: only style, combine, recognise and pin overflow

## 5. Review findings and release checks

- [x] 5.1 Share includes a comment or text that is still being typed: render with the field's text without committing it, and key the share cache on that text; verify by typing a comment and clicking Share
- [x] 5.2 Undo while a field is open drops the field first, so it never points at another mark or pops an unrelated undo step; verify with draw box, Undo, type, and with double-click, Undo, Esc
- [x] 5.3 Colour and size changes commit the open comment before recording an undo step, then open its field again; verify with double-click, type, new colour, Return: Undo brings back the colour with the comment as typed, a second Undo the old comment
- [x] 5.4 Closing the editor or quitting saves a comment that is still being typed; verify by reopening from Recent Captures after Cmd+W during an edit
- [x] 5.5 Keyboard flow with an auto-opened empty field: Return copies and closes, Esc closes the window, Cmd+C copies, as without the field; letter and digit keys type the comment, since a comment may start with any of them; verify each key right after drawing a box
- [x] 5.6 Share files go into a folder per editor, the cache checks the file still exists, and files from an earlier run are removed at launch; verify with two editors open in the same second
- [x] 5.7 Opening a comment and closing it unchanged leaves no undo step; verify Undo after double-click and Return
- [x] 5.8 Device menu is disabled during the countdown; picking the camera already in use keeps the bubble where it is; verify on the panel
- [x] 5.9 Plates stay inside the picture on both sides, and the field does not cover the step circle; verify with steps and boxes at the left and right edges
- [x] 5.10 Doc comments back on Recorder and CameraBubble; icon-only panel buttons get spoken labels; verify by reading the source and with VoiceOver
- [ ] 5.11 Try each scenario in the specs in the installed app: box comment, step caption, edit, undo, recording with a chosen device

## Workflow follow-up

- Commit, push and release 1.2 with a new disk image once the user agrees.
- Archive this change after release so the specs take in its requirements.
