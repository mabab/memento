# menu-bar-app Specification

## Purpose
How the app lives on the Mac: an icon in the menu bar instead of a Dock icon, its menu, and launch behaviour.

## Requirements

### Requirement: Menu bar presence
The app SHALL run without a Dock icon and SHALL show a Polaroid icon in the menu bar whose menu lists every capture and recording with its shortcut, Recent Captures, Open Screenshots Folder, Launch at Login, Language and Quit.

#### Scenario: Recording in progress
- **WHEN** a recording is running
- **THEN** the menu bar icon shows a red dot and the menu starts with Stop Recording

### Requirement: First launch and reopening
On the first launch the app SHALL say that it lives in the menu bar and which shortcut captures an area; opening the app again while it runs (from Applications, Launchpad or Spotlight) SHALL open its menu.

#### Scenario: Opened again
- **WHEN** the user opens Memento from Spotlight while it is running
- **THEN** its menu bar menu opens

### Requirement: Launch at login
The menu SHALL switch launching at login on and off.

#### Scenario: Turn on
- **WHEN** the user turns on Launch at Login
- **THEN** the app starts after the next login
