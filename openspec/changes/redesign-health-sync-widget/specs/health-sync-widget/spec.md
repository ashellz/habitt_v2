## ADDED Requirements

### Requirement: Enable-sync sequencing
Turning on Health sync for a habit SHALL request Health permission if it has not already been granted, SHALL turn sync back off without opening the metric picker if permission is denied, and SHALL open the metric-picker dialog only after permission is confirmed granted — whether it was already granted or just accepted through the OS prompt triggered by this action.

#### Scenario: Permission already granted
- **WHEN** the user turns Health sync on and the app already has Health permission
- **THEN** the metric-picker dialog opens immediately, with no OS permission prompt shown

#### Scenario: Permission requested and accepted
- **WHEN** the user turns Health sync on, permission has not yet been granted, and the user accepts the resulting OS permission prompt
- **THEN** the metric-picker dialog opens after the prompt is dismissed, not before or during it

#### Scenario: Permission requested and denied
- **WHEN** the user turns Health sync on, permission has not yet been granted, and the user denies the resulting OS permission prompt
- **THEN** Health sync for the habit is turned back off and the metric-picker dialog never opens

### Requirement: Metric-picker dialog presentation
The habit sheet SHALL present Health metric selection as a pill-style trigger that opens a sheet dialog, replacing any wrapped/chip-style multi-option layout. Each metric SHALL render as a single row with its icon on the left, its label, and a trailing chevron; tapping a row SHALL both select that metric and close the dialog in one action, with no separate confirm/cancel controls. The currently selected metric's row SHALL be visually distinguished with a background tint of the app's main color at 20% opacity.

#### Scenario: Opening the picker
- **WHEN** the user taps the metric pill trigger
- **THEN** a sheet dialog opens listing every Health metric supported on the current platform, each as an icon-left / label / chevron-right row

#### Scenario: Selecting a metric
- **WHEN** the user taps any metric row in the picker
- **THEN** that metric becomes the habit's selected Health metric and the dialog closes immediately, without a separate confirmation step

#### Scenario: Indicating the current selection
- **WHEN** the picker dialog is open and a metric is already selected for the habit
- **THEN** that metric's row is shown with a background tint of the main color at 20% opacity, and no other row is tinted

### Requirement: Dual-mode metrics support both duration and count
`workouts` and `mindfulness` SHALL each support two aggregation modes for the same underlying Health data: total duration across all matching sessions in the day, or a count of matching sessions in the day. The habit's tracking type SHALL determine which aggregation is used, and the user SHALL be able to choose between the two for any habit linked to one of these two metrics.

#### Scenario: Selecting duration mode
- **WHEN** a habit is linked to `workouts` (or `mindfulness`) with tracking type set to duration
- **THEN** the habit's progress is the summed duration of all matching sessions for the day

#### Scenario: Selecting count mode
- **WHEN** a habit is linked to `workouts` (or `mindfulness`) with tracking type set to amount
- **THEN** the habit's progress is the number of matching sessions recorded for the day

### Requirement: Auto-selected metrics hide the tracking-type choice
For every Health metric other than `workouts` and `mindfulness`, the habit's tracking type SHALL be determined automatically by the metric (no user choice), and the habit sheet SHALL show only the goal-value entry matching that tracking type — never a duration-vs-amount toggle.

#### Scenario: Steps habit shows no toggle
- **WHEN** a habit is linked to the `steps` metric
- **THEN** the habit sheet shows only an amount (count) goal entry, with no duration/amount toggle visible

#### Scenario: Bedtime habit shows no toggle
- **WHEN** a habit is linked to the `bedtime` metric
- **THEN** the habit sheet shows only the time-of-day target and tolerance controls, with no duration/amount toggle visible

### Requirement: Tolerance-based completion for amount goals
An amount-tracked habit's completion SHALL be `amountCompleted >= amount - toleranceMinutes`, where `toleranceMinutes` defaults to zero. This SHALL apply uniformly to every amount-tracked habit, so existing habits with no tolerance set are unaffected. The `sleep` Health metric SHALL be amount-tracked and SHALL expose a user-configurable tolerance using the same Loose/Regular/Strict presets already used for `bedtime`/`wakeTime`.

#### Scenario: Default tolerance leaves existing behavior unchanged
- **WHEN** an amount-tracked habit has no tolerance explicitly set (tolerance is zero)
- **THEN** it completes only when its progress meets or exceeds its full goal, exactly as before this change

#### Scenario: Sleep habit completes within tolerance
- **WHEN** a `sleep`-linked habit has an 8-hour target with a 1-hour tolerance and the day's recorded sleep is 7 hours
- **THEN** the habit is marked complete

#### Scenario: Sleep habit fails outside tolerance
- **WHEN** a `sleep`-linked habit has an 8-hour target with a 1-hour tolerance and the day's recorded sleep is 6 hours 49 minutes
- **THEN** the habit is not marked complete

#### Scenario: Sleeping past the target always completes
- **WHEN** a `sleep`-linked habit's recorded sleep meets or exceeds its target, regardless of tolerance
- **THEN** the habit is marked complete

### Requirement: Original tracking-type selector visibility follows sync state
The habit sheet's original amount/duration tracking-type selector SHALL be hidden while Health sync is on for a metric with an automatically-determined tracking type, SHALL remain fully visible (toggle and value entry) while Health sync is on for a dual-mode metric (`workouts`, `mindfulness`), and SHALL be fully restored to its pre-sync, freely-editable state the moment Health sync is turned off for that habit.

#### Scenario: Sync on, auto-selected metric
- **WHEN** Health sync is on and the habit is linked to a metric other than `workouts` or `mindfulness`
- **THEN** the original tracking-type toggle is not shown

#### Scenario: Sync on, dual-mode metric
- **WHEN** Health sync is on and the habit is linked to `workouts` or `mindfulness`
- **THEN** the original tracking-type toggle and its matching value entry are both shown

#### Scenario: Sync turned off
- **WHEN** the user turns Health sync off for a habit
- **THEN** the original tracking-type selector returns to its default, freely user-editable state

### Requirement: Health metric naming reflects dual-mode support
The Health metric formerly named `exerciseMinutes` SHALL be renamed `workouts`, and the metric formerly named `mindfulMinutes` SHALL be renamed `mindfulness`. Habits already persisted with the old names SHALL continue to deserialize to the correct renamed metric.

#### Scenario: New habit uses the renamed metric
- **WHEN** a user links a new habit to workout tracking
- **THEN** the habit's stored Health metric is `workouts`, not `exerciseMinutes`

#### Scenario: Previously persisted habit still loads correctly
- **WHEN** a habit record persisted before this change with Health metric `exerciseMinutes` (or `mindfulMinutes`) is loaded
- **THEN** it is treated as linked to `workouts` (or `mindfulness`) respectively, with no loss of its other settings
