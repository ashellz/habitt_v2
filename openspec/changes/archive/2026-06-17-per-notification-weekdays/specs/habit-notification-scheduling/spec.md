## ADDED Requirements

### Requirement: Per-notification-time weekday scoping

Each habit notification time SHALL carry an optional set of weekdays (`days`, ISO 1=Monday … 7=Sunday). An empty set means "follow the habit schedule" (the reminder fires on every day the habit appears). A non-empty set restricts the reminder to those weekdays.

#### Scenario: Reminder follows habit schedule by default
- **WHEN** a habit notification time has an empty `days` set
- **THEN** the reminder is scheduled on every day within the horizon that the habit appears on

#### Scenario: Reminder restricted to specific weekdays
- **WHEN** a habit notification time has `days` = {Mon, Tue, Wed, Thu, Fri}
- **THEN** the reminder is scheduled only on days that are both within the habit schedule AND fall on one of those weekdays

#### Scenario: Two reminders with different weekdays on one habit
- **WHEN** a habit has a 07:00 reminder with `days` = {Mon–Fri} and a 10:00 reminder with `days` = {Sat, Sun}
- **THEN** the 07:00 reminder fires only on weekdays and the 10:00 reminder fires only on weekends

### Requirement: Notification firing is the intersection of habit schedule and reminder weekdays

A restricted reminder SHALL fire on a given day only when the habit appears on that day AND that day's weekday is in the reminder's `days` set.

#### Scenario: Day in reminder set but habit not scheduled
- **WHEN** a weekly habit is scheduled Mon/Wed/Fri and a reminder is restricted to {Tue}
- **THEN** no notification fires for that reminder (the habit never appears on Tuesday)

#### Scenario: Day in habit schedule but not in reminder set
- **WHEN** a daily habit has a reminder restricted to {Mon}
- **THEN** the reminder fires only on Mondays even though the habit appears every day

### Requirement: Notification time dialog provides a follow-schedule toggle

When the notification time dialog is opened for a habit (`isHabit == true`), it SHALL show a "Follow habit schedule" toggle that is ON by default. Turning it OFF SHALL reveal the weekday selector with an animated transition.

#### Scenario: Toggle on hides the selector
- **WHEN** the dialog opens with the toggle ON
- **THEN** only the time picker is shown and the saved reminder has an empty `days` set

#### Scenario: Toggle off reveals the selector
- **WHEN** the user turns the toggle OFF
- **THEN** the weekday selector animates in with all selectable days preselected

#### Scenario: Editing an already-restricted reminder
- **WHEN** the dialog opens for a reminder that already has a non-empty `days` set
- **THEN** the toggle is OFF and the selector shows the reminder's saved days

### Requirement: At least one day required to save a restricted reminder

When the toggle is OFF, the dialog's save button SHALL be disabled unless at least one weekday is selected.

#### Scenario: No days selected
- **WHEN** the toggle is OFF and the user deselects all weekdays
- **THEN** the save button is disabled

#### Scenario: One or more days selected
- **WHEN** the toggle is OFF and at least one weekday is selected
- **THEN** the save button is enabled

### Requirement: Weekly-fixed habits constrain selectable days

When the habit is weekly and fixed to specific scheduled days, the selector SHALL grey out (make non-interactive) the weekdays the habit is not scheduled on, and SHALL show the tip "Habit will never appear on disabled days, to change this edit your scheduling options". The preselected days on toggle-off SHALL be the habit's scheduled days only.

#### Scenario: Non-scheduled weekday is disabled
- **WHEN** a weekly habit is scheduled Mon/Wed/Fri and the user turns the toggle OFF
- **THEN** Tue, Thu, Sat, Sun are greyed out and non-interactive, and Mon/Wed/Fri are preselected

#### Scenario: Intersection can never be empty for weekly-fixed
- **WHEN** the selectable days are constrained to the habit's scheduled days and at least one is selected
- **THEN** the reminder always fires on at least one day the habit appears

### Requirement: Schedule-dependency tip shown for non-daily habits

For every non-daily habit, the dialog SHALL show a tip below the selector. Daily habits SHALL NOT show a tip. Weekly-fixed habits show the constraint tip; monthly, custom, and flexible-weekly habits show a generic tip explaining the reminder only fires on days the habit is scheduled. The tip uses the same font, color, and size as the helper text in the weekly schedule dialog.

#### Scenario: Daily habit shows no tip
- **WHEN** the habit schedule is daily
- **THEN** no tip is shown

#### Scenario: Flexible weekly habit shows generic tip
- **WHEN** the habit is weekly with no fixed days (e.g. 3× per week)
- **THEN** the generic tip is shown (the habit may stop appearing once the weekly target is met)

#### Scenario: Monthly or custom habit shows generic tip
- **WHEN** the habit schedule is monthly or custom
- **THEN** the generic tip is shown

### Requirement: Notification row reflects restriction

The notification time row SHALL display the localized initials of the reminder's selected weekdays, comma-separated, in place of the generic "Time" label when the reminder is restricted. An unrestricted reminder keeps the existing label.

#### Scenario: Restricted reminder shows day initials
- **WHEN** a reminder is restricted to {Mon, Wed, Fri}
- **THEN** the row label shows the localized initials for those days, comma-separated

#### Scenario: Unrestricted reminder shows default label
- **WHEN** a reminder has an empty `days` set
- **THEN** the row shows the existing default label

### Requirement: Weekday set persists and syncs

The `days` set SHALL be persisted with the habit and included in change detection so day-only edits are not lost. Reminders saved before this feature SHALL load with an empty `days` set.

#### Scenario: Day-only edit is detected and synced
- **WHEN** a user changes only a reminder's weekdays (same time)
- **THEN** the change is detected, timestamped, and survives a sync merge

#### Scenario: Legacy reminder loads as follow-schedule
- **WHEN** a reminder persisted before this feature is loaded
- **THEN** its `days` set is empty and it follows the habit schedule
