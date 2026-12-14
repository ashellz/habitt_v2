## ADDED Requirements

### Requirement: Strip recenters on externally-driven selected-day changes

When `HabitProvider.selectedDate` changes to a value different from what the strip last observed — through any path other than the strip's own calendar-selection handling (e.g. a habit notification tap setting the selected day) — the strip SHALL extend its loaded range to include that day if needed and animate-scroll to center it, using the same mechanism used for calendar-selected days. This SHALL happen even while the strip's widget is not the visible top of the navigation stack, since its state is kept alive.

#### Scenario: Notification tap selects a day outside the visible window
- **WHEN** a habit notification tap sets `selectedDate` to a day not currently visible in the strip, while `HabitDetailsPage` is pushed on top of the main page
- **THEN** the strip extends its loaded range if needed and centers on that day, so it is already positioned correctly once the user returns to the main page

#### Scenario: Notification tap selects a day already in view
- **WHEN** a habit notification tap sets `selectedDate` to a day already within the strip's currently visible range
- **THEN** the strip centers on that day without needing to load additional days

#### Scenario: No redundant re-centering
- **WHEN** `selectedDate` is set to the same value the strip already last centered on
- **THEN** the strip does not trigger a redundant scroll animation
