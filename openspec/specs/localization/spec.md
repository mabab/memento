# localization Specification

## Purpose
The interface in English and Ukrainian, chosen by the user or following the system language.

## Requirements

### Requirement: Interface language
Every text in the interface SHALL be available in English and Ukrainian; the menu SHALL offer Same as System, English and Українська, and the choice SHALL apply at once and be remembered.

#### Scenario: Switch to Ukrainian
- **WHEN** the user chooses Українська in the Language menu
- **THEN** the menu and every later window and message are in Ukrainian without restarting the app

#### Scenario: Plural forms
- **WHEN** a message counts seconds or items in Ukrainian
- **THEN** the Ukrainian plural form fits the number (1 секунда, 3 секунди, 5 секунд)
