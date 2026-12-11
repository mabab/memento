## Context

Memento is a menu bar app with no server of its own. Both Dropbox and Google require an OAuth app registered by a developer; shipping one shared app would mean a review by each provider and a secret inside a public binary.

## Goals / Non-Goals

**Goals:**
- One click from a capture or a recording to a link on the clipboard.
- Each person uses their own Dropbox app or Google OAuth client, so no keys ship with Memento.

**Non-Goals:**
- Uploading automatically after every capture.
- Other clouds (iCloud, OneDrive, S3) and choosing the link's expiry or password.
- A progress bar for big uploads; a toast says the upload is running.

## Decisions

- **OAuth with PKCE and a loopback redirect.** The sign-in page opens in the default browser; it comes back to a one-off listener on port 53135 of the loopback interface, which checks the path and the `state` before taking the code and closes. It gives up after five minutes, and the Connect button turns into Cancel meanwhile. Dropbox needs the redirect `http://localhost:53135/memento` registered in its app; a Google Desktop client accepts any loopback port, at `127.0.0.1`.
- **Only refresh tokens are stored**, in the Keychain (service "Memento Cloud", this device only, after first unlock), with the app key, client ID and client secret. Access tokens live in memory and are renewed a minute before they expire. Changing a key drops the old sign-in.
- **Dropbox: App folder access.** Memento sees only `Apps/<app name>`. Files up to 64 MB go in one request, bigger ones in an upload session of 64 MB parts. The link is `create_shared_link_with_settings`; when the file already has one, the existing link is used.
- **Google Drive: the `drive.file` scope.** Memento sees only the files it made. Uploads go into a "Memento" folder at the top of My Drive, made when it is missing, as a resumable upload; the file then gets an "anyone with the link can view" permission and its `webViewLink` is copied.
- **Which cloud gives links** is a setting; when the chosen one is not connected, the other connected one is used. With none, the button opens the Cloud Links window.
- **The editor uploads what is on the canvas**, rendered like Save; the thumbnail uploads the capture as a PNG or the recording's MP4 as it is.

## Risks / Trade-offs

- A Google client in Testing gets refresh tokens that expire after 7 days; the window says so. Publishing the client removes the limit.
- Port 53135 may be taken by another app; signing in then says so and can be retried.
- Anyone with a link can open the file: that is the point of the feature, and the window says it.
