## ADDED Requirements

### Requirement: Record a window
Record Window (⌥⇧⌘6) SHALL light up the window under the mouse and pick it on a click, Esc cancelling. The video SHALL cover the place of the picked window and show only that app's windows, with its menus, sheets and popovers, and the camera bubble; other apps' windows SHALL be left out even when on top. The setup panel, countdown and sources SHALL work as for the screen and an area.

#### Scenario: Another window on top
- **WHEN** the user records a browser window while a chat window lies over part of it
- **THEN** the video shows the browser and the camera bubble, without the chat window

#### Scenario: The app's menu
- **WHEN** the user opens a menu of the recorded app during the recording
- **THEN** the menu is in the video

#### Scenario: Window closed before the start
- **WHEN** the picked window is closed during the countdown
- **THEN** the recording does not start and a message says the window is no longer open

#### Scenario: Cancel picking
- **WHEN** the user presses Esc while picking a window
- **THEN** nothing is recorded and the previous app comes back to the front
