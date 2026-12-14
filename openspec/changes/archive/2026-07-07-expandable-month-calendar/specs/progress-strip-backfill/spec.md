## ADDED Requirements

### Requirement: Chunked backward loading
The main-page day strip SHALL initially display the last 30 past days (plus future fill days to the end of the current week) and SHALL append older days in 15-day chunks when the user scrolls within approximately 7 day-widths of the oldest loaded day. Loading SHALL stop at `dateJoined`; no days before it are ever added. Appending older days SHALL NOT visibly shift the days currently on screen.

#### Scenario: Scrolling left loads older days
- **WHEN** the user scrolls the strip to within the trigger distance of the oldest loaded day and older days exist after `dateJoined`
- **THEN** a chunk of up to 15 older days is appended without any visible jump of the on-screen days

#### Scenario: Backfill stops at dateJoined
- **WHEN** the loaded range reaches `dateJoined`
- **THEN** no further days are appended and the strip's left edge is the `dateJoined` day

### Requirement: Strip extends to calendar-selected day
When a day older than the strip's currently loaded range is selected from the month calendar, the strip SHALL extend its loaded range to include that day (plus a small buffer) and animate-scroll to center it after the overlay collapses.

#### Scenario: Selecting a day beyond the loaded range
- **WHEN** the user selects a day in the month calendar that is older than the strip's oldest loaded day
- **THEN** the strip's date range extends to include that day and the strip animate-scrolls to center it

### Requirement: Collapsed strip behavior preserved
With backfill in place, the strip SHALL preserve its existing collapsed behaviors: it opens positioned at the right edge (today at the right), the right-edge arrow hint appears only when scrolled away from the right edge and returns to today when tapped, day pills keep their existing visuals and selection rules (no selection before `dateJoined` or after today), and progress arcs animate as they do today.

#### Scenario: Initial position at right edge
- **WHEN** the main page opens with today selected
- **THEN** the strip is positioned at its right edge showing today as the rightmost selectable day

#### Scenario: Right-edge hint after backfill
- **WHEN** the user has scrolled left into backfilled days
- **THEN** the right-edge arrow hint is visible and tapping it returns the strip to today

### Requirement: Shared day-progress cache
Day progress values SHALL be computed via a single shared in-memory cache keyed by normalized date, used by both the strip and the month calendar. The cache SHALL be cleared when `HabitProvider.dataVersion` changes and updated for individual days on same-version changes (today or the selected day). Progress SHALL be computed at most once per week per cache fill (one `getThisWeekProgress` call caches all seven returned days).

#### Scenario: Strip and calendar show identical progress
- **WHEN** the same day is visible in both the strip and the expanded month calendar
- **THEN** both render the same progress value from the shared cache

#### Scenario: Data change invalidates cache
- **WHEN** `dataVersion` changes (e.g., after a backup restore or sync)
- **THEN** the cache is cleared and visible days recompute their progress

#### Scenario: Completing a habit updates today only
- **WHEN** the user completes a habit for today without a `dataVersion` change
- **THEN** only today's cached progress is recomputed and its arc animates to the new value
