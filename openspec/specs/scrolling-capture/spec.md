# scrolling-capture Specification

## Purpose
One tall (or wide) picture of content that does not fit on the screen: the app scrolls the content by itself and stitches the frames.

## Requirements

### Requirement: Automatic scrolling capture
Scrolling Capture (⇧⌘9) SHALL let the user pick an area, then scroll the content under it by itself and stitch the frames into one picture until the end of the content is reached.

#### Scenario: Long page
- **WHEN** the user starts a scrolling capture over a web page
- **THEN** the page scrolls on its own and the result is one picture of the whole scrolled length

#### Scenario: End of content
- **WHEN** two frames in a row show no new content
- **THEN** the capture finishes and the stitched picture is delivered like any other capture

### Requirement: Stopping and limits
Esc SHALL stop a scrolling capture and keep what was stitched so far; a picture SHALL NOT grow beyond 40,000 pixels in the scrolling direction.

#### Scenario: Esc
- **WHEN** the user presses Esc during a scrolling capture
- **THEN** scrolling stops and the picture stitched so far is delivered

#### Scenario: Limit reached
- **WHEN** the stitched picture reaches the size limit
- **THEN** the capture stops and says that the maximum size was reached

### Requirement: Manual scrolling as a fallback
When the content does not scroll by itself, the app SHALL let the user scroll by hand and SHALL warn when scrolling is too fast to stitch.

#### Scenario: Too fast
- **WHEN** a frame has no overlap with the previous one
- **THEN** the user is asked to scroll back a bit and stitching continues from the last good frame

### Requirement: Sideways capture
Scrolling Capture Sideways (⌥⇧⌘9) SHALL do the same horizontally.

#### Scenario: Wide table
- **WHEN** the user starts a sideways capture over a wide table
- **THEN** the result is one wide picture of the whole scrolled width
