# sensitive-data Specification

## Purpose
Covering private data on a capture with one click before it is shared.

## Requirements

### Requirement: Hide sensitive data
One button SHALL find email addresses, payment card numbers that pass the Luhn check, IPv4 addresses, phone numbers in international format, JSON web tokens and common API keys (OpenAI-style, GitHub, AWS, Slack, Google, long mixed tokens) in the picture and cover each with a solid box.

#### Scenario: Card and email
- **WHEN** the picture shows an email address and a valid card number and the user presses the button
- **THEN** both are covered and the user is told how many items were hidden

#### Scenario: Not a card
- **WHEN** a 16-digit number fails the Luhn check
- **THEN** it is not covered

#### Scenario: Nothing found
- **WHEN** no sensitive data is found
- **THEN** the user is told so and the picture is unchanged

### Requirement: Covers are ordinary marks
Each cover SHALL be a mark that can be moved, resized, deleted or undone like any other.

#### Scenario: Undo
- **WHEN** the user presses ⌘Z after hiding sensitive data
- **THEN** all covers from that click go away
