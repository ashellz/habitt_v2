## ADDED Requirements

### Requirement: Completable habits toggle in place on the Up next widget
On iOS 17+ and Android, tapping the trailing indicator of a completable habit row in the Up next widget (checkbox habits, and amount or duration habits without Health sync) SHALL toggle the habit's completion state directly on the widget without opening the Habitt app.

#### Scenario: Complete an unchecked checkbox habit
- **WHEN** the user taps the grey checkmark indicator on an unchecked checkbox habit in Up next
- **THEN** the widget marks the habit as completed (`done`) immediately without launching the app

#### Scenario: Complete an unfinished or partial amount or duration habit
- **WHEN** the user taps the unchecked checkmark or partial progress pie on an amount or duration habit (without Health sync) in Up next
- **THEN** the widget marks the habit 100% completed (setting displayed progress to today's target and showing the filled accent check) immediately without launching the app

#### Scenario: Un-complete a completed habit
- **WHEN** the user taps the filled accent check on a completed completable habit still visible in Up next
- **THEN** the widget marks the habit un-completed (`todo`, resetting displayed progress to `0`) immediately without launching the app

#### Scenario: iOS 15–16 fallback
- **WHEN** the user runs Habitt on iOS 15 or iOS 16 and taps anywhere on a habit row in Up next
- **THEN** the widget opens that habit's details page in the app instead of invoking an interactive intent

### Requirement: Health-synced and time-of-day habits are read-only on Up next
Health-linked habits and time-of-day habits SHALL NOT be toggled from the home screen widget. Their trailing indicator SHALL reflect their current progress state and tapping anywhere on the row SHALL open the habit's details page.

#### Scenario: Read-only habit with no progress shows an arrow
- **WHEN** a Health-linked or time-of-day habit in Up next has no progress yet (`todo`)
- **THEN** the row displays a subtle right-pointing arrow instead of an empty checkmark circle, and tapping the row or arrow opens that habit's details page

#### Scenario: Read-only habit with partial progress shows the progress pie
- **WHEN** a Health-linked or time-of-day habit in Up next has partial progress (`partial`)
- **THEN** the row displays the progress pie indicator, and tapping the row or pie opens that habit's details page without toggling completion

#### Scenario: Read-only habit that is completed shows the filled check
- **WHEN** a Health-linked or time-of-day habit in Up next is already completed (`done`)
- **THEN** the row displays the filled accent check, and tapping the row or check opens that habit's details page without un-completing it

### Requirement: Widget actions update all widgets immediately without flicker
Completing or un-completing a habit from Up next SHALL immediately reflect across all four home screen widgets (Up next, Today ring, Streak, Streak week) via an optimistic overlay, without waiting for Flutter to rewrite the snapshot and without flickering back when the app drains the action.

#### Scenario: Today ring updates immediately
- **WHEN** the user completes or un-completes a counted habit from Up next
- **THEN** Today ring immediately updates its `done/total` count, its segments (or continuous progress fill above 8 habits), and switches to or from the center accent check when the day becomes perfect

#### Scenario: Up next rolls over section or shows Day complete
- **WHEN** the user completes the last remaining habit in the currently displayed Up next section
- **THEN** Up next immediately switches to the next section that still has an unfinished required habit (following the builder's section priority), or displays "Day complete" if all required habits for today are now done

#### Scenario: Up next keeps max three rows with done habits making room
- **WHEN** a section has more than three required habits and the user completes one of the visible rows
- **THEN** Up next immediately recomputes the visible three rows in app order, dropping done habits first to surface remaining unfinished habits in that section

#### Scenario: Streak surfaces reflect a newly completed perfect day
- **WHEN** the user completes the final required habit of today from Up next while today was not yet marked perfect in the snapshot
- **THEN** the Streak card, Streak week card, and Up next streak tile immediately show the incremented streak count, healthy styling, perfect badge, and today's completed week marker

#### Scenario: No flicker when the app confirms the action
- **WHEN** the app drains a widget action, removes it from the pending queue, and writes a new snapshot containing the action's id in `watchAcks`
- **THEN** the widget keeps showing the updated state continuously until the acknowledged snapshot arrives, at which point the overlay prunes the confirmed action

### Requirement: Widget actions are durably queued and never lost before the app opens
Every widget completion or un-completion SHALL be written durably to native on-device storage with the exact local day key before returning, and SHALL be drained through the app's existing action pipeline (`WatchSyncService` / `HabitProvider.applyWatchAction`) so changes persist across process termination, device restarts, and midnight day rollovers.

#### Scenario: App is running when tapped
- **WHEN** the user taps a checkmark on Up next while Habitt is open, or running in the background (on iOS: not suspended; on Android: its Flutter engine attached)
- **THEN** the native side durably enqueues the action, notifies the running app, and the app drains it silently (without sound), updates Hive/stats/sync, and writes an acknowledged snapshot

#### Scenario: App is suspended or fully terminated when tapped
- **WHEN** the user taps a checkmark on Up next while Habitt is suspended or not running
- **THEN** the action remains durably stored on the device and is applied automatically the next time Habitt opens or resumes

#### Scenario: Tap on a widget still showing yesterday
- **WHEN** the user taps a checkmark on a row drawn for a day that is no longer the current shown day (the widget had not redrawn after midnight yet)
- **THEN** no action is queued and the widgets are redrawn for the current day

#### Scenario: Toggle is not exposed as a Shortcut
- **WHEN** the user browses the Shortcuts app, Siri or Spotlight actions on iOS
- **THEN** the widget's toggle intent is not offered there

#### Scenario: Midnight passes before the app opens
- **WHEN** the user completes a habit on Up next before midnight, does not open Habitt until the next day, and then opens Habitt
- **THEN** at midnight the widgets roll over cleanly to tomorrow's habits, and when Habitt opens the queued action is applied to yesterday's recorded day so the completion and streak are preserved

#### Scenario: Rapid toggle collapses to the latest intent
- **WHEN** the user taps a habit's checkmark to complete it and then taps again to un-complete it before Habitt drains the queue
- **THEN** both the widget overlay and the app's drain collapse to the latest action (`uncomplete`), acknowledging the superseded action without leaving the habit completed

#### Scenario: Compatibility with watch apps
- **WHEN** a user has both home screen widgets and an Apple Watch or Wear OS watch
- **THEN** actions from both sources share the same action format, deduplication, collapsing, and `watchAcks` protocol without conflict, and the snapshot version remains `1`
