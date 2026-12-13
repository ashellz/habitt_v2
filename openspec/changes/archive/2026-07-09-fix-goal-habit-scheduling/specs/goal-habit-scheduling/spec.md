## ADDED Requirements

### Requirement: Critical-day determination for target-only weekly/monthly habits
For a weekly or monthly habit with no specific days selected (`selectedDaysAWeek`/`selectedDaysAMonth` empty) and a target count, the system SHALL compute, for any given day in the current period, `owed = target - effectiveCompletedSoFar` and `daysLeft = remaining days in the period including that day`. A day SHALL be considered **critical** when `owed >= daysLeft`.

#### Scenario: Non-critical day with no progress is not due
- **WHEN** a weekly habit has a target of 3, zero completions so far this week, and the day being evaluated is a past day with more days remaining in the week than are owed (e.g. Monday of a Monday-start week)
- **THEN** the day is not critical and, having no progress, is excluded from the habit's due-day set for that period

#### Scenario: Critical day is always due regardless of completion
- **WHEN** a weekly habit has a target of 3, zero completions so far this week, and the day being evaluated is a past day where the days remaining equal what's still owed (e.g. the 3rd-to-last day of the week)
- **THEN** the day is critical and is included in the habit's due-day set for that period, whether or not it was completed

#### Scenario: Early completion shrinks the critical window
- **WHEN** a weekly habit has a target of 3 and the user completes it once mid-week, reducing `owed` to 2
- **THEN** the critical window for the remainder of the week starts later (covers only the last 2 days with remaining days owed), compared to the window that would apply with zero completions

#### Scenario: Today is always live regardless of criticality
- **WHEN** the day being evaluated is the current day and the habit's target for the period has not yet been met
- **THEN** the habit appears in today's habit list and can be completed, independent of whether today is critical

#### Scenario: Monthly habits follow the identical rule
- **WHEN** a monthly habit has no specific days selected and a target count
- **THEN** the same `owed >= daysLeft` critical-day determination applies, using the number of days remaining in the calendar month in place of the week

### Requirement: Streak calculation credits completed non-critical days
`Habit.streak` and `Habit.longestStreak` recomputation SHALL include a day in the completed/miss evaluation when that day is critical, OR when that day has recorded progress (completed, or partial amount/duration progress), even if the day was not critical.

#### Scenario: Non-critical day completed early is credited
- **WHEN** a target-only weekly habit is completed on a non-critical day (before the critical window begins)
- **THEN** that day counts as a completion toward the habit's streak, not as a skipped/absent day

#### Scenario: Non-critical day with zero progress does not break the streak
- **WHEN** a target-only weekly habit has zero progress on a non-critical day
- **THEN** that day is excluded from streak evaluation entirely (neither a completion nor a miss), and does not consume the streak's miss tolerance

### Requirement: perfectDaysStreak and day-progress reflect critical-day-only due status
The set of habits counted as "required" for a given day's completion status (perfectDaysStreak classification) and for that day's progress fraction SHALL exclude a target-only weekly/monthly habit on a non-critical day with zero progress.

#### Scenario: A day is not downgraded by a non-critical, unmet target habit
- **WHEN** all of a day's other required habits are completed, and the only unmet habit is a target-only weekly/monthly habit on a non-critical day with zero progress for that habit
- **THEN** the day's completion status is not downgraded due to that habit, and perfectDaysStreak is unaffected

#### Scenario: A day is downgraded when a critical target habit is missed
- **WHEN** a target-only weekly/monthly habit is not completed on a critical day and has no partial progress that day
- **THEN** the day's completion status reflects the miss for that habit, consistent with existing miss handling for other habit types
