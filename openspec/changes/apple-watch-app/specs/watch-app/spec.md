## ADDED Requirements

### Requirement: Today's habit list
The watch app SHALL show the habits of the current day from the latest snapshot, in app order, grouped by part of day (Any time, Morning, Afternoon, Evening) with optional habits in a final "Optional" group. Each row SHALL show the habit's emoji, name (as localized in the snapshot), its progress text when it has a tracking type (no "Done" label on completed habits), and the same indicator the phone's habit card uses: the grey check for no progress, the progress pie for partial progress and the filled accent check when done. Progress changes SHALL animate, never snap. Once the snapshot's `nextDayStartsAt` has passed, the app SHALL show the `tomorrow` block instead of `today`.

#### Scenario: List matches the phone
- **WHEN** the phone has 4 habits today (2 Morning, 1 Evening, 1 optional) and the watch app is opened
- **THEN** the watch shows Morning (2 rows), Evening (1 row) and Optional (1 row) in the same order as the phone's home page

#### Scenario: Indicator matches the phone
- **WHEN** "Read" has 3 of 10 pages, "Floss" has nothing yet and "Make bed" is done
- **THEN** "Read" shows a 30% pie, "Floss" the grey check and "Make bed" the filled accent check, and "Make bed" has no progress text

#### Scenario: Progress animates
- **WHEN** a habit's progress changes from 30% to 80% (logged on the watch or from a new snapshot)
- **THEN** its pie tweens to 80% instead of jumping

#### Scenario: Day rolls over without the phone
- **WHEN** the watch app is open past `nextDayStartsAt` and no new snapshot has arrived
- **THEN** the watch shows the `tomorrow` block

### Requirement: Complete and uncomplete from the watch
Tapping a row whose habit is not done SHALL complete it, and tapping a row whose habit is done SHALL un-complete it, for habits without a tracking type and for amount/duration habits. The row SHALL update immediately with a success haptic on completion, without waiting for the phone.

#### Scenario: Complete a simple habit
- **WHEN** the user taps a not-done habit with no tracking type
- **THEN** the row shows done immediately, a success haptic plays, and a `complete` action is sent to the phone

#### Scenario: Undo a completion
- **WHEN** the user taps a done habit
- **THEN** the row shows not done immediately and an `uncomplete` action is sent to the phone

### Requirement: Log amount and duration progress
For habits whose snapshot `log.watchLoggable` is true and `log.type` is `amount` or `duration`, the watch SHALL offer a log view (opened with a long press on the row, or a dedicated log button on the row) that adjusts the value with +/− buttons and the Digital Crown in `log.step` increments, shows `value / target unit`, and sends a single absolute value once the value settles.

#### Scenario: Log pages with the crown
- **WHEN** the user opens the log view for "Read" (target 10 pages, value 3) and turns the crown to 8
- **THEN** the view shows "8 / 10 pages", and about 0.8 s after the crown stops one `setAmount` action with value 8 is sent

#### Scenario: Reaching the target completes the habit
- **WHEN** the logged value reaches the target
- **THEN** the row shows done after returning to the list

### Requirement: Read-only rows for habits the watch can't log
Habits with `log.watchLoggable` false (Health-linked, time-of-day tracking) SHALL be shown with their state and progress text, but SHALL NOT be completable or loggable from the watch. Tapping them SHALL show a short note that they update from the iPhone.

#### Scenario: Health-linked habit
- **WHEN** the user taps a Steps habit linked to Health
- **THEN** no action is sent and a note says it updates from the iPhone

### Requirement: Empty and unavailable states
The watch app SHALL show a dedicated state when there's no snapshot yet ("Open Habitt on your iPhone"), when the snapshot has no habits at all, when nothing is scheduled today, when every counted habit is done (day complete, with the list still reachable), and when the snapshot version is newer than the watch supports ("Update Habitt").

#### Scenario: First launch before the phone sent anything
- **WHEN** the watch app opens and has never received a snapshot
- **THEN** it shows "Open Habitt on your iPhone"

#### Scenario: Snapshot from a newer phone
- **WHEN** the watch receives a snapshot with `v` higher than it supports
- **THEN** it shows the update message and keeps the last snapshot it understood

### Requirement: Watch UI follows the app's look and language
The watch app SHALL use the snapshot's dark-theme accent colour and SHALL show its own UI strings in the languages the widgets support, falling back to English.

#### Scenario: Accent theme change
- **WHEN** the user switches the accent theme on the phone
- **THEN** after the next snapshot the watch uses the new accent
