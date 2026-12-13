## ADDED Requirements

### Requirement: Phone sends the snapshot to the watch
Whenever the widget snapshot is written, the phone SHALL send the same JSON to the paired watch as its WatchConnectivity application context, and SHALL also message it directly when the watch is reachable. Nothing SHALL be sent when no watch is paired or the watch app isn't installed. No data SHALL leave the user's devices.

#### Scenario: Completion on the phone reaches an open watch app
- **WHEN** the user completes a habit in the phone app while the watch app is open
- **THEN** the watch shows it as done within a few seconds

#### Scenario: Watch app opened later
- **WHEN** the phone wrote a snapshot while the watch app was closed
- **THEN** the watch app shows that snapshot the next time it opens

### Requirement: Snapshot carries logging information
Each habit in a snapshot day block SHALL include `completed` and a `log` object with `type` (amount, duration, timeOfDay or null), `target`, `value` (durations in seconds), `unit` (localized like the habit card), `step` (1 for amount, 60 for duration) and `watchLoggable`. `watchLoggable` SHALL be false for Health-linked and time-of-day habits. These fields SHALL be additive, and snapshot `v` SHALL stay 1.

#### Scenario: Duration habit fields
- **WHEN** "Meditate" has a 10 minute target and 4 minutes logged
- **THEN** its entry has `log.type` "duration", `target` 600, `value` 240, `step` 60, `watchLoggable` true

#### Scenario: Existing widgets unaffected
- **WHEN** the snapshot gains the new fields
- **THEN** all four home screen widgets render exactly as before

### Requirement: Watch actions are absolute and idempotent
The watch SHALL send actions as `{v, id, type, habitId, day, value?, at}` with `type` one of `complete`, `uncomplete`, `setAmount`, `setDuration`, carrying absolute values rather than increments. It SHALL use a direct message when the phone is reachable and a guaranteed background transfer otherwise.

#### Scenario: Duplicate delivery
- **WHEN** the same action id arrives twice
- **THEN** it's applied once

#### Scenario: Phone out of range
- **WHEN** the user completes a habit while the iPhone is unreachable
- **THEN** the action is delivered once the devices reconnect

### Requirement: Durable action queue on the phone
The phone SHALL store each received action durably before applying it, keeping only the action with the latest `at` per (habitId, day). Actions SHALL be applied through the app's own habit logic (the same as in-app completion, un-check and progress logging, without completion sound), immediately when the Flutter app is running, otherwise on the next app start or resume. An action SHALL be removed from the queue only after it was applied or deliberately dropped.

#### Scenario: App running in the background
- **WHEN** the phone app is suspended in memory and the watch sends `complete` for "Shower"
- **THEN** "Shower" is completed on the phone, streak and stats update, and the widgets refresh without the user opening the app

#### Scenario: App not running
- **WHEN** the phone app was terminated and the watch sends `setAmount` 8 for "Read"
- **THEN** the action stays queued and is applied the next time the app opens

#### Scenario: Several changes collapse
- **WHEN** the watch sends `setAmount` 5, then 8, for the same habit and day before the queue is drained
- **THEN** only the value 8 is applied

#### Scenario: Habit deleted in the meantime
- **WHEN** a queued action refers to a habit that's deleted or paused
- **THEN** it's dropped without changing anything and still acknowledged

#### Scenario: Health-linked habit guard
- **WHEN** a `setAmount` arrives for a habit that's Health-linked
- **THEN** it's dropped and acknowledged

### Requirement: Optimistic watch state with acknowledgement
The watch SHALL show its own unacknowledged actions on top of the latest snapshot. The phone SHALL list the ids of the last 50 applied or dropped actions in the snapshot's `watchAcks`. The watch SHALL forget an action once its id appears in `watchAcks`, or once the action's day is no longer the shown day.

#### Scenario: Confirmed by the phone
- **WHEN** the watch completed "Shower" and the next snapshot lists that action id in `watchAcks`
- **THEN** the watch drops the local overlay and shows the phone's values, including the updated streak

#### Scenario: Not yet applied
- **WHEN** the phone app isn't running and a newer snapshot without the ack arrives
- **THEN** the watch keeps showing "Shower" as done

### Requirement: Protocol versioning
Snapshot `v` and action `v` SHALL only increase for breaking changes, and additive fields SHALL NOT change them. Both sides SHALL ignore unknown fields. The phone SHALL accept every action version it has ever shipped, and SHALL keep actions with an unknown higher `v` in the queue unapplied, not drop them. The watch SHALL show an update message for a snapshot `v` it doesn't support.

#### Scenario: Old watch, new phone
- **WHEN** the phone supports action `v` 2 and receives a `v` 1 action
- **THEN** it applies the action

#### Scenario: New watch, old phone
- **WHEN** the phone receives an action with a `v` it doesn't know
- **THEN** the action stays queued until an app update can apply it
