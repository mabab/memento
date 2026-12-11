## Why

After a capture people almost always want to mark it up or share it, so a small thumbnail they have to click first is one step too many.

## What Changes

- A still capture opens straight in the editor; it is still copied to the clipboard and added to the history.
- The thumbnail card stays only for recordings, and gains a Copy a link button.

## Capabilities

### New Capabilities

### Modified Capabilities

- `capture`: delivery of a capture opens the editor instead of a thumbnail.
- `quick-access`: the card is shown after a recording only.

## Impact

- `Sources/History/History.swift` (`Captured.deliver`), `Sources/History/QuickAccess.swift`, README.
