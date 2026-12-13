## ADDED Requirements

### Requirement: Drag-to-expand gesture
The main page SHALL provide a drag handle below the day strip, and a downward vertical drag starting on the handle or anywhere on the strip SHALL interactively expand the strip into a month calendar overlay. Upward vertical drags starting on the strip SHALL NOT be claimed by the expansion gesture and SHALL continue to scroll the main page. Horizontal drags on the strip SHALL continue to scroll the strip, and taps on day pills SHALL continue to select days.

#### Scenario: Drag down on the strip opens the calendar
- **WHEN** the user drags downward starting on a day pill or the drag handle
- **THEN** the overlay height follows the finger, the strip cross-fades out, and the month calendar fades in

#### Scenario: Release past threshold snaps open
- **WHEN** the user releases a downward drag with expansion past the midpoint or with downward fling velocity
- **THEN** the overlay animates to the fully expanded state

#### Scenario: Release before threshold snaps closed
- **WHEN** the user releases a downward drag before the midpoint without downward fling velocity
- **THEN** the overlay animates back to the collapsed strip

#### Scenario: Upward drag on the strip scrolls the page
- **WHEN** the user drags upward starting on the strip while the overlay is collapsed
- **THEN** the main page list scrolls and the overlay does not open

### Requirement: Expanded overlay presentation
The expanded calendar SHALL render as an overlay card anchored to the top of the screen, covering the greeting and top section, with the content behind it dimmed by a scrim using the app-standard barrier color (`cp.greyText.darken()` at 30% alpha). The habit list behind the scrim SHALL remain live (it reflects day selection changes immediately).

#### Scenario: Expanded state covers top section with scrim
- **WHEN** the overlay is fully expanded
- **THEN** the calendar card covers the greeting and strip area, and the remaining page content is dimmed by the standard barrier color

### Requirement: Collapse gestures
The expanded overlay SHALL collapse when the user drags the handle upward or taps the scrim outside the calendar card.

#### Scenario: Scrim tap collapses
- **WHEN** the user taps the dimmed area outside the expanded calendar card
- **THEN** the overlay animates closed back to the strip

#### Scenario: Handle drag-up collapses
- **WHEN** the user drags the handle upward while expanded
- **THEN** the overlay follows the drag and snaps closed on release past the threshold

### Requirement: Month view rendering
The month calendar SHALL display one month in a Monday-first grid with locale-aware day-of-week labels, a header showing the localized month and year with previous/next chevrons, and day cells rendered with the same day-number and progress-arc visuals as the strip. Progress arcs SHALL use the same color thresholds as the strip. Days outside the displayed month, days before `dateJoined`, and days after today SHALL render in the disabled style used by existing calendars.

#### Scenario: Day cell shows progress arc
- **WHEN** a day within the displayed month has recorded progress
- **THEN** its cell shows the day number with a progress arc matching the strip's visual style and colors

#### Scenario: Future days render disabled
- **WHEN** the displayed month contains days after today
- **THEN** those cells render in the disabled style and are not tappable

### Requirement: Month navigation
The month calendar SHALL support changing months via horizontal swipe and via header chevrons. Navigation SHALL be clamped to the range from the month of `dateJoined` through the current month; chevrons outside this range SHALL render disabled.

#### Scenario: Swipe changes month within range
- **WHEN** the user swipes horizontally on the expanded calendar
- **THEN** the calendar pages to the adjacent month, staying within the clamped range

#### Scenario: Cannot navigate past current month
- **WHEN** the calendar displays the current month
- **THEN** the forward chevron is disabled and forward swipe does not page

### Requirement: Day selection auto-collapses
Tapping a selectable day (between `dateJoined` and today inclusive) in the month calendar SHALL set it as the app's selected date, collapse the overlay, and scroll the strip to show the selected day.

#### Scenario: Selecting a past day
- **WHEN** the user taps a selectable past day in the expanded calendar
- **THEN** `HabitProvider.setSelectedDate` is called with that day, the overlay animates closed, and the strip scrolls to center the selected day

#### Scenario: Tapping a disabled day
- **WHEN** the user taps a day before `dateJoined` or after today
- **THEN** nothing is selected and the overlay stays open
