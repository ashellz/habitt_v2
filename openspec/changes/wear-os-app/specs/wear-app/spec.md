## ADDED Requirements

### Requirement: Today's habit list on Wear OS
The Wear OS app SHALL show the habits of the current day from the latest snapshot, in app order, grouped by part of day (Any time, Morning, Afternoon, Evening) with optional habits in a final "Optional" group, under a "Today" header with a done/total bar. Each row SHALL show the habit's emoji, name (as localized in the snapshot), its progress text when it has a tracking type (no "Done" label on completed habits), and the indicator the phone's habit card uses: the grey check for no progress, the progress pie for partial progress and the filled accent check when done. Done rows SHALL be tinted with the accent like the phone's completed card. Progress changes SHALL animate, never snap. The list SHALL scroll with the crown or bezel. Once the snapshot's `nextDayStartsAt` has passed, the app SHALL show the `tomorrow` block instead of `today`.

#### Scenario: List matches the phone
- **WHEN** the phone has 4 habits today (2 Morning, 1 Evening, 1 optional) and the Wear OS app is opened
- **THEN** the watch shows Morning (2 rows), Evening (1 row) and Optional (1 row) in the same order as the phone's home page

#### Scenario: Indicator matches the phone
- **WHEN** "Read" has 3 of 10 pages, "Floss" has nothing yet and "Make bed" is done
- **THEN** "Read" shows a 30% pie, "Floss" the grey check, and "Make bed" the filled accent check on an accent-tinted row without progress text

#### Scenario: Progress animates
- **WHEN** a habit's progress changes from 30% to 80% (logged on the watch or from a new snapshot)
- **THEN** its pie tweens to 80% instead of jumping

#### Scenario: Day rolls over without the phone
- **WHEN** the app is open past `nextDayStartsAt` and no new snapshot has arrived
- **THEN** the watch shows the `tomorrow` block

### Requirement: Complete and uncomplete from the Wear OS app
Tapping the check of a habit that is not done SHALL complete it, and tapping the check of a done habit SHALL un-complete it, for habits without a tracking type and for amount/duration habits. For a habit without a tracking type the whole row SHALL act as the check. The row SHALL update immediately, with a confirm haptic on completion, without waiting for the phone.

#### Scenario: Complete a simple habit
- **WHEN** the user taps a not-done habit with no tracking type
- **THEN** the row shows done immediately, a confirm haptic plays, and a `complete` action is sent to the phone

#### Scenario: Undo a completion
- **WHEN** the user taps the check of a done habit
- **THEN** the row shows not done immediately and an `uncomplete` action is sent to the phone

### Requirement: Log amount and duration progress with rotary input
For habits whose snapshot `log.watchLoggable` is true, tapping the row (outside the check) SHALL open a log screen that shows the value, "of <target>" and a progress ring along the screen edge, and adjusts the value with − / + buttons and the crown or bezel in `log.step` increments (1 for amounts, 1 minute for durations). The screen SHALL send one absolute value about 0.8 s after the value settles, and SHALL send a pending value when the user leaves the screen. The value SHALL never go below 0.

#### Scenario: Log pages with the crown
- **WHEN** the user opens "Read" (target 10 pages, value 3) and turns the crown five detents
- **THEN** the screen shows 8 "of 10 pages", and about 0.8 s after the last detent one `setAmount` action with value 8 is sent

#### Scenario: Log minutes with the buttons
- **WHEN** the user opens "Meditate" (target 10 min, 6 min logged) and taps "+1m" twice
- **THEN** the screen shows 8m and one `setDuration` action with value 480 is sent

#### Scenario: Reaching the target completes the habit
- **WHEN** the logged value reaches the target
- **THEN** a confirm haptic plays and the habit's row shows done after going back

#### Scenario: Leaving before the debounce
- **WHEN** the user changes the value and swipes back within 0.8 s
- **THEN** the new value is still sent

### Requirement: Read-only habits on Wear OS
Habits that are Health-linked or tracked by time of day SHALL be shown with their state and progress text, but SHALL NOT be completable or loggable from the watch. Tapping one SHALL open a screen with its progress and a note: for Health-linked habits that they update from Health Connect on the phone (with the Health Connect logo), otherwise that they're logged on the phone.

#### Scenario: Health Connect habit
- **WHEN** the user taps a Steps habit synced from Health Connect
- **THEN** no action is sent, and a screen shows the steps progress with "Updates from Health Connect on your phone"

### Requirement: Empty and unavailable states on Wear OS
The Wear OS app SHALL show a dedicated state when it has no snapshot yet ("Open Habitt on your phone"), when the snapshot has no habits at all, when nothing is scheduled today, when every counted habit is done (day complete with the app's streak flame and the streak count, and a "Show habits" button that opens the list), and when the snapshot version is newer than the app supports ("Update Habitt").

#### Scenario: First launch before the phone sent anything
- **WHEN** the app opens and has never received a snapshot
- **THEN** it shows "Open Habitt on your phone"

#### Scenario: Day complete
- **WHEN** the last counted habit of the day is completed
- **THEN** the app shows "Day complete" with the streak, and "Show habits" still opens the list

#### Scenario: Snapshot from a newer phone app
- **WHEN** the watch receives a snapshot with `v` higher than it supports
- **THEN** it shows the update message and keeps the last snapshot it understood

### Requirement: Wear OS UI follows the app's look and language
The Wear OS app SHALL use the snapshot's dark-theme accent colour and the same colours, indicator and art as the Apple Watch app. It SHALL show its texts from the snapshot in the phone app's language, using the Android wording ("phone", "Health Connect"), and before the first snapshot its own string resources in the languages the app supports, falling back to English.

#### Scenario: Accent theme change
- **WHEN** the user switches the accent theme on the phone
- **THEN** after the next snapshot the watch uses the new accent

#### Scenario: App language differs from the watch's
- **WHEN** the phone app is set to German and the watch to English
- **THEN** the watch shows "Heute" and the German habit names after the first sync
