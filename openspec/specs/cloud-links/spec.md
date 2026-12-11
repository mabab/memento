# cloud-links Specification

## Purpose
A link to a capture or a recording in the user's own Dropbox or Google Drive, copied in one click, short-lived or long, for anyone with the link or only for the user's organization, with keys that each person brings and keeps in the Keychain.

## Requirements

### Requirement: Copy a cloud link
The editor toolbar and the thumbnail of a recording SHALL have a Copy Link button that uploads the file to the user's connected Dropbox or Google Drive and puts a link to it on the clipboard. A toast SHALL say that the upload is running, then that the link is copied, or why it failed. The editor SHALL upload the picture as it is on the canvas.

#### Scenario: Link to a recording
- **WHEN** Dropbox is connected and the user clicks Copy Link on the thumbnail of a recording
- **THEN** the MP4 is uploaded to the app's Dropbox folder and its shared link is on the clipboard

#### Scenario: Link from the editor
- **WHEN** Google Drive is connected and the user draws an arrow and clicks Copy Link in the editor
- **THEN** a PNG with the arrow is uploaded to the Memento folder in Google Drive, anyone with the link can view it, and the link is on the clipboard

#### Scenario: Nothing connected
- **WHEN** no cloud is connected and the user clicks Copy Link
- **THEN** a toast asks to connect Dropbox or Google Drive and the Cloud Links window opens

#### Scenario: Upload fails
- **WHEN** the upload or the link fails
- **THEN** a toast shows the service's reason and the clipboard is not changed

### Requirement: Own keys for each cloud
The Cloud Links window, opened from the menu bar menu, SHALL let each person connect their own Dropbox app by its App key and their own Google OAuth client by its Client ID and Client secret, with the steps to create them, and SHALL let them pick which cloud gives the links.

#### Scenario: Connect Dropbox
- **WHEN** the user pastes the App key, presses Connect and allows access in the browser
- **THEN** the browser page says Memento is connected and the window shows Dropbox as connected

#### Scenario: Key changed
- **WHEN** the user changes the App key of a connected Dropbox
- **THEN** the old sign-in is dropped and Dropbox shows as not connected

#### Scenario: Disconnect
- **WHEN** the user presses Disconnect
- **THEN** the sign-in is removed from the Keychain and Copy Link no longer uses that cloud

### Requirement: Safe sign-in
Signing in SHALL happen in the browser with PKCE and SHALL accept only an answer that reaches the loopback interface carrying the state it sent. The keys and the sign-ins SHALL be kept in the Keychain on this Mac and SHALL NOT be sent anywhere but to the provider.

#### Scenario: Forged answer
- **WHEN** a request reaches the sign-in listener with a state other than the one sent
- **THEN** signing in fails and no token is requested

#### Scenario: Request from the network
- **WHEN** another computer sends a request to port 53135 of this Mac during sign-in
- **THEN** the listener does not accept it

### Requirement: Short and long links
Each Copy Link SHALL offer a short link and a long link. The file of a short link SHALL be deleted from the cloud after the time set in Cloud Links (an hour, a day or 7 days), checked when Memento starts and every five minutes while it runs; a long link's file SHALL stay. A deletion that fails SHALL be tried again, and a file already gone SHALL be forgotten.

#### Scenario: Short link expires
- **WHEN** the user copies a short link with a day set and Memento runs a day later
- **THEN** the file is deleted from the cloud and the link no longer opens

#### Scenario: Long link
- **WHEN** the user copies a long link
- **THEN** the file stays in the cloud until the user deletes it

### Requirement: Links for the organization only
Cloud Links SHALL let the user choose who can open links: anyone with the link, or only their organization. For the organization, Google Drive SHALL share the file with the domain of the signed-in Google Workspace account without listing it in search, and Dropbox SHALL make a team-only link. When the account has no organization, Copy Link SHALL fail with a reason that says so.

#### Scenario: Personal Gmail account
- **WHEN** Only my organization is chosen and Google Drive is connected with a gmail.com account
- **THEN** a toast says a Google Workspace account is needed, and no link is copied
