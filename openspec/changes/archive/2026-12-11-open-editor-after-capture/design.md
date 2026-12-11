## Context

Every still capture goes through `Captured.deliver`, which copied the picture, added it to the history and showed a thumbnail card. Pinned captures, text recognition and QR codes take other paths.

## Goals / Non-Goals

**Goals:**
- One step from a capture to the editor.

**Non-Goals:**
- A setting to bring the picture thumbnail back.
- A large window for recordings: the editor is for pictures, and a video already plays from its card.

## Decisions

- **`Captured.deliver` opens the editor** with the new history record, so the marks are saved into that record as before. Esc closes the editor and Return copies and closes, which keeps a capture that needs no marks just as quick.
- **The card code for pictures stays** unused for now: it is small, and removing it touches drag and drop shared with video cards.
