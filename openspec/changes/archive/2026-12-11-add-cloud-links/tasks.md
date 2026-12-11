## 1. Sign-in

- [x] 1.1 `Keychain` for the keys and refresh tokens, this device only
- [x] 1.2 `OAuth.signIn` with PKCE (S256), state, a loopback listener on port 53135 that checks path and state, a five-minute timeout and cancel
- [x] 1.3 `Web` helpers: strict form encoding, ASCII JSON for Dropbox headers, the service's own error messages

## 2. Clouds

- [x] 2.1 Dropbox: connect, renew the access token, upload in one request or in 64 MB parts, create or reuse a shared link
- [x] 2.2 Google Drive: connect, renew the access token, find or make the Memento folder, resumable upload, anyone-with-the-link permission, `webViewLink`
- [x] 2.3 `CloudLinks.copyLink` with toasts; the chosen cloud, or the other connected one

## 3. Interface

- [x] 3.1 Cloud Links window with the steps, the keys, Connect, Disconnect and Cancel, and the choice of cloud
- [x] 3.2 Copy Link on the thumbnail of captures and recordings, in the editor toolbar, and Cloud Links… in the menu
- [x] 3.3 Ukrainian translations, README

## 4. Safer links

- [x] 4.1 Short and long links in a menu on the link buttons; short links' files deleted after an hour, a day or 7 days by a sweep at launch and every five minutes
- [x] 4.2 Who can open: anyone with the link, or only the organization (Google Workspace domain, Dropbox team audience)

## 5. Checks

- [x] 5.1 Offline: form and header encoding; the listener takes the right code, refuses another state, reports the provider's error, cancels, and is not reachable from the network; both token endpoints report their errors
- [x] 5.2 The window in English and Ukrainian
- [ ] 5.3 Live with a real Dropbox app: connect, link to a picture, link to a video over 64 MB, a second link to the same file, disconnect
- [ ] 5.4 Live with a real Google client: connect, link to a picture and to a video, the link opens in a private window, disconnect
- [ ] 5.5 Live: a short link of an hour stops opening after an hour; organization-only links open for a colleague and not in a private window
