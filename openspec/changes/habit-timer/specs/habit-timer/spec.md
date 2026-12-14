## ADDED Requirements

### Requirement: Duration habit opens the timer

Tapping the progress control of a duration-tracked habit for **today** SHALL
open the `TimerDialog`. When the selected day is a past day, the duration habit
SHALL open the Log Progress dialog directly instead.

#### Scenario: Today's duration habit opens the timer

- **WHEN** the user taps a duration habit's progress control while the selected day is today
- **THEN** the `TimerDialog` opens

#### Scenario: Past-day duration habit opens Log Progress

- **WHEN** the user taps a duration habit's progress control while the selected day is a past day
- **THEN** the Log Progress dialog opens and no timer session is started

### Requirement: Timer lifecycle

The timer SHALL support start, pause, resume, and stop. Elapsed time SHALL be
computed from a stored wall-clock start/resume timestamp plus banked
accumulated seconds, not from a continuously running countdown. Stopping the
timer SHALL bank its elapsed seconds into the habit's `durationCompleted` and
clear the active session.

#### Scenario: Start then stop banks elapsed time

- **WHEN** the user starts a timer, lets 90 seconds pass, and stops it
- **THEN** the habit's `durationCompleted` increases by 90 seconds
- **AND** no active timer session remains

#### Scenario: Pause holds elapsed time

- **WHEN** the user pauses the timer
- **THEN** elapsed time stops advancing
- **AND** resuming continues from the paused elapsed value

### Requirement: Only one active timer

The system SHALL allow at most one active timer session at a time. Starting a
timer for a second habit while one is active SHALL prompt the user to stop the
current timer first.

#### Scenario: Starting a second timer prompts to stop the first

- **WHEN** a timer is running for habit A and the user starts a timer for habit B
- **THEN** the user is prompted to stop habit A's timer before habit B's timer starts

### Requirement: Timer state survives backgrounding and app kill

The active timer session SHALL be persisted to a device-local store that is
excluded from backup and cross-device sync, and SHALL be restored after
backgrounding or a full app kill. On restore, elapsed time SHALL be recomputed
from the stored timestamp.

#### Scenario: Elapsed time is correct after backgrounding

- **WHEN** the user starts a timer, backgrounds the app for 5 minutes, and returns
- **THEN** the elapsed time reflects the full 5 minutes

#### Scenario: Running timer is recovered after app kill

- **WHEN** the app is killed while a timer is running and later relaunched
- **THEN** the persisted session is available for recovery with elapsed time recomputed from its timestamp

### Requirement: Clock changes do not distort elapsed time

The system SHALL add no elapsed time for a gap where the device clock has moved
backward relative to the stored resume timestamp, and SHALL cap or ignore a
computed gap that exceeds a sanity ceiling rather than bank an absurd amount.

#### Scenario: Clock moved backward adds nothing

- **WHEN** the device clock is set earlier than the stored resume timestamp and the app resumes
- **THEN** no elapsed time is added for that interval

#### Scenario: Absurd forward gap is capped

- **WHEN** the computed elapsed gap on resume exceeds the sanity ceiling
- **THEN** the elapsed time is capped or ignored rather than banked in full

### Requirement: Elapsed time is attributed to the start day

The session SHALL record the calendar day (`dayKey`) at start, and all banked
time SHALL be attributed to that day's habit even when the session crosses
midnight.

#### Scenario: Cross-midnight session counts toward the start day

- **WHEN** a timer starts at 23:50 and stops at 00:20 the next calendar day
- **THEN** the banked time is added to the habit on the day the timer started

### Requirement: Live progress reflection without per-second persistence

While a timer is running, the habit's progress circle SHALL reflect elapsed time
live by reading the in-memory session. `durationCompleted` SHALL be persisted to
storage only at boundaries: pause, stop, complete, and app-background — not on
every tick.

#### Scenario: Circle updates live while running

- **WHEN** a timer is running for a habit
- **THEN** the habit's progress circle advances in real time
- **AND** `durationCompleted` is not written to storage on every second

#### Scenario: Boundary flush persists progress

- **WHEN** the timer is paused, stopped, the habit completed, or the app backgrounded
- **THEN** the elapsed time is flushed into `durationCompleted` in storage

### Requirement: Timer counts into overtime with an overlapping ring

The timer SHALL count up from zero through the target and continue into
overtime. When elapsed progress exceeds the target, the ring SHALL render the
overflow as an arc overlaid on the completed base ring, visually distinguished
(accent color and a shadow at the leading tip).

#### Scenario: Overtime overlays the ring

- **WHEN** `durationCompleted` exceeds `duration`
- **THEN** the ring shows a full base ring plus an overlaid arc for the overflow fraction
- **AND** the overlaid arc is visually distinguished from the base ring

### Requirement: Complete fills to target and pauses

While progress is below target, a "Complete habit" action SHALL set
`durationCompleted` to the target, pause the timer, and mark the habit complete.
Once complete, the "Complete habit" action SHALL be hidden while the timer
controls remain available for overtime, and the timer baseline SHALL be reset to
the target so resumed overtime banks from there.

#### Scenario: Complete below target fills and pauses

- **WHEN** the user taps "Complete habit" with progress below target
- **THEN** `durationCompleted` is set to the target
- **AND** the timer is paused
- **AND** the habit is marked complete

#### Scenario: Complete button hidden once complete

- **WHEN** the habit is complete
- **THEN** the "Complete habit" action is hidden
- **AND** the timer controls remain usable for overtime

### Requirement: Manual log-progress is gated by the timer

The manual Log Progress action SHALL be disabled while the timer is running,
with a hint to pause first. When the timer is paused, manual editing SHALL be
allowed, and on save the timer baseline SHALL reset so that resuming continues
from the edited `durationCompleted`.

#### Scenario: Log Progress disabled while running

- **WHEN** the timer is running
- **THEN** the Log Progress action is disabled
- **AND** a hint explains to pause the timer to edit progress manually

#### Scenario: Baseline resets after paused manual edit

- **WHEN** the timer is paused, the user edits progress manually and saves, then resumes
- **THEN** the resumed timer continues banking from the edited `durationCompleted`

### Requirement: Timer guards for paused, deleted, and removed habits

The habit progress control SHALL be disabled for a paused or deleted habit, with
a hint explaining why. If the habit owning the active session is paused,
deleted, or archived, the active session SHALL be cleared.

#### Scenario: Paused habit control is disabled

- **WHEN** a habit is paused
- **THEN** its progress control is disabled and a hint explains why

#### Scenario: Deleting the timed habit clears the session

- **WHEN** the habit that owns the active timer session is deleted
- **THEN** the active session is cleared

### Requirement: Cold-start recovery prompt

On launch with a persisted running session, the system SHALL prompt the user to
keep or discard it, showing the current elapsed state (including if it elapsed
long ago). Keeping SHALL resume the session; discarding SHALL clear it without
banking time.

#### Scenario: Keep resumes the recovered session

- **WHEN** the app launches with a persisted running session and the user chooses keep
- **THEN** the session resumes with elapsed time recomputed under the clock guard

#### Scenario: Discard clears without banking

- **WHEN** the app launches with a persisted running session and the user chooses discard
- **THEN** the session is cleared and no time is banked into the habit
