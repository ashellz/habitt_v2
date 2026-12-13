## ADDED Requirements

### Requirement: Anytime target is independent of day selection
The `weeklyTarget` in `StateProvider` SHALL NOT be automatically reset to 1 when `selectedDaysAWeek` is cleared. The period target and the specific-days selection are independent: the target auto-updates only when days are being **added** (set to the count of selected days); clearing all days leaves the target at its current value.

#### Scenario: Clearing selected days preserves anytime target
- **WHEN** `StateProvider.selectedDaysAWeek` setter is called with an empty set
- **THEN** `weeklyTarget` retains its previous value (it is NOT reset to 1)

#### Scenario: Setting specific days auto-sets target to day count
- **WHEN** `StateProvider.selectedDaysAWeek` setter is called with a non-empty set of N days
- **THEN** `weeklyTarget` is set to N

#### Scenario: Toggling the last day off preserves target
- **WHEN** `StateProvider.toggleWeeklyDay()` is called and removes the only remaining selected day
- **THEN** `weeklyTarget` retains its previous value

#### Scenario: Toggling a day on auto-sets target
- **WHEN** `StateProvider.toggleWeeklyDay()` is called and the resulting days set is non-empty with N days
- **THEN** `weeklyTarget` is set to N

### Requirement: Schedule dialog cancel correctly restores anytime target
`ScheduleDialogSnapshot.restore()` and `WeeklyScheduleDialog._handleExitAttempt()` SHALL restore `weeklyTarget` to the exact value captured before the dialog was opened, regardless of the `selectedDaysAWeek` value.

#### Scenario: Restore with empty selectedDaysAWeek and target > 1
- **WHEN** a snapshot is restored where `selectedDaysAWeek = {}` and `weeklyTarget = 3`
- **THEN** `StateProvider.weeklyTarget` equals 3 after restore

#### Scenario: Cancel after incrementing target then changing days
- **WHEN** user opens WeeklyScheduleDialog with `weeklyTarget = 3, selectedDaysAWeek = {}`
- **AND** user changes target to 5 then exits with cancel
- **THEN** `StateProvider.weeklyTarget` is restored to 3

### Requirement: Anytime habit with target > 1 appears on each day until target is met
An "anytime" weekly habit with `weeklyTarget = N` and `selectedDaysAWeek = []` SHALL appear in the today's habit list on every day of the week until `timesCompletedThisWeek >= N`, regardless of whether it was completed on a prior day in the same week.

#### Scenario: Habit with target 3 still appears after 2 completions
- **WHEN** a weekly anytime habit has `weeklyTarget = 3` and has been completed twice this week
- **THEN** `_appearsOnDay` returns `true` for remaining days in the week

#### Scenario: Habit disappears only after all completions are met
- **WHEN** a weekly anytime habit has `weeklyTarget = 3` and has been completed 3 times this week
- **THEN** `_appearsOnDay` returns `false` for remaining days in the week (and `habit.completed` determines same-day visibility)

### Requirement: Same rules apply for monthly anytime habits
All requirements above apply symmetrically to `monthlyTarget`, `selectedDaysAMonth`, `toggleMonthlyDay`, and `ScheduleDialogSnapshot.restore()` for the monthly dimension.

#### Scenario: Clearing selected month days preserves monthly target
- **WHEN** `StateProvider.selectedDaysAMonth` setter is called with an empty set
- **THEN** `monthlyTarget` retains its previous value

#### Scenario: Monthly anytime habit appears until monthly target is met
- **WHEN** a monthly anytime habit has `monthlyTarget = 5` and has been completed 3 times this month
- **THEN** `_appearsOnDay` returns `true` for remaining days in the month
