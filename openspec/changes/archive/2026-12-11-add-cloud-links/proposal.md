## Why

Sharing a capture or a recording often means sending a link rather than a file: a video is too big for a chat, and a link opens in a browser on any device. People already keep their files in Dropbox or Google Drive, so Memento should upload there and copy a link.

## What Changes

- A Copy Link button on the thumbnail of a capture or a recording, and in the editor toolbar: it uploads the file to the user's Dropbox or Google Drive and puts a link anyone can open on the clipboard.
- A Cloud Links window, opened from the menu bar menu, where each person connects their own Dropbox app or Google OAuth client with their own keys, and picks which cloud gives the links.
- Keys and sign-ins are kept in the Keychain on this Mac; nothing goes through a Memento server.

## Capabilities

### New Capabilities

- `cloud-links`: uploading to the user's own Dropbox or Google Drive and copying a public link.

### Modified Capabilities

## Impact

- `Sources/Cloud` (new): `OAuth.swift` (PKCE sign-in in the browser with a loopback redirect, HTTP helpers), `Dropbox.swift`, `GoogleDrive.swift`, `CloudLinks.swift`, `CloudSettings.swift`.
- `Sources/Common/Keychain.swift` (new), `Toast.swift` (how long a toast stays).
- `Sources/History/QuickAccess.swift`, `Sources/Editor/Editor.swift`, `Editor+Toolbar.swift`, `Sources/App/AppDelegate.swift`: the buttons and the menu item.
- `Sources/Common/Localization.swift`: the new strings in Ukrainian.
