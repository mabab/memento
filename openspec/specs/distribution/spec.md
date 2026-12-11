# distribution Specification

## Purpose
How Memento is built and installed: a disk image for users, a local build for development.

## Requirements

### Requirement: Disk image
A release SHALL be a disk image named Memento-<version>.dmg that shows the app, a link to Applications and a background that tells the user to drag the app into Applications and how to open it the first time.

#### Scenario: Install
- **WHEN** the user opens the disk image and drags Memento onto Applications
- **THEN** Memento is installed in Applications

### Requirement: Signing
Release builds SHALL be signed ad hoc so that no personal certificate details go into a public download; local builds SHALL be signed with the developer's own certificate so that macOS permissions survive rebuilds.

#### Scenario: Rebuild keeps permissions
- **WHEN** the developer rebuilds and reinstalls locally
- **THEN** Screen Recording permission does not have to be granted again

### Requirement: Platform
The app SHALL require a Mac with Apple Silicon and macOS 26 or later and SHALL have no third-party runtime dependencies.

#### Scenario: Older macOS
- **WHEN** the user tries to open the app on macOS 15
- **THEN** macOS refuses to open it because the minimum version is not met
