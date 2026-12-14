## ADDED Requirements

### Requirement: Suggestions are computed from logged history at the current goal

For each required habit that tracks an amount or a duration, the app SHALL compute goal suggestions from the habit's last 14 concluded calendar days (today excluded). It SHALL use only days on which the habit was scheduled, not skipped and not paused, and whose usual goal equals the habit's current usual goal. A habit with fewer than 7 such days SHALL get no suggestion. A day's value SHALL be the real logged amount or duration, compared with the usual goal, including on lighter days.

#### Scenario: Not enough history at the current goal

- **WHEN** the habit's goal was changed 5 days ago and it has 5 qualifying days at the new goal
- **THEN** no suggestion SHALL be produced for that habit

#### Scenario: Lighter day scored against the usual goal

- **WHEN** a qualifying day was a lighter day with 18 logged against a usual goal of 30
- **THEN** the analysis SHALL treat that day as 18 of 30 (not met)

#### Scenario: Habits without a numeric goal are skipped

- **WHEN** a habit is optional, has no tracking type, or tracks a time of day
- **THEN** no suggestion SHALL be produced for that habit

### Requirement: Lower suggestion

The app SHALL suggest lowering the usual goal when the goal was met on fewer than 40% of the qualifying days, or when 3 or more of the qualifying days were lighter days. The suggested value SHALL be the median of the non-zero values, rounded down to a clean step. When only the lighter days triggered it (the goal was met on 40% or more of the days), the median SHALL use only the non-zero days below the goal. It SHALL be at least one step and below the usual goal. If no such value exists, no lower suggestion SHALL be produced.

#### Scenario: Usually stops short of the goal

- **WHEN** a 30 min habit was met on 2 of 14 days and the non-zero days have a median of 20 min
- **THEN** the app SHALL suggest lowering it to 20 min

#### Scenario: Repeated lighter days

- **WHEN** a habit was met on 8 of 14 days, of which 3 were lighter days
- **THEN** the app SHALL produce a lower suggestion

### Requirement: Raise suggestion

The app SHALL suggest raising the usual goal when the goal was met on at least 85% of the qualifying days and the value was at least 1.2 times the goal on at least 60% of them. The suggested value SHALL be the median value, rounded down to a clean step. It SHALL be capped at 1.5 times the usual goal and SHALL be at least one step above the usual goal; otherwise no raise suggestion SHALL be produced.

#### Scenario: Regularly goes past the goal

- **WHEN** a 6-glass habit was met on 14 of 14 days, reached 8 or more glasses (1.2 times the goal) on 9 of them, and the median was 8
- **THEN** the app SHALL suggest raising it to 8 glasses

#### Scenario: Meets the goal exactly every day

- **WHEN** a habit was met every day but never reached 1.2 times the goal
- **THEN** no raise suggestion SHALL be produced

### Requirement: Recent week must agree

A lower or raise suggestion SHALL be produced only if the same rule also holds on the most recent 7 qualifying days, and there are at least 4 of them. On those 7 days the lighter-day count for a lower suggestion SHALL be 2 instead of 3.

#### Scenario: One bad week after a good one

- **WHEN** the 14-day window meets the lower rule only because of the earlier 7 days, and the most recent 7 days met the goal 6 times
- **THEN** no lower suggestion SHALL be produced

### Requirement: All-or-nothing habits get no goal suggestion

When at least 60% of the qualifying days below the goal had no progress at all, and fewer than 2 days had partial progress, the app SHALL produce no suggestion for that habit.

#### Scenario: Done fully or not at all

- **WHEN** a habit was met on 4 of 14 days and the other 10 days had zero progress
- **THEN** no suggestion SHALL be produced

### Requirement: Clean rounding steps

Suggested and offered values SHALL be rounded to clean steps in the habit's unit:
- amounts: steps of 1 below 10, 5 from 10 to under 100, 10 from 100;
- durations: steps of 1 minute below 10 minutes, 5 minutes from 10 minutes to under 2 hours, 15 minutes from 2 hours.

#### Scenario: Duration median rounds down

- **WHEN** the median of a duration habit is 23 min 40 s
- **THEN** the suggested value SHALL be 20 min

#### Scenario: Small amount keeps single steps

- **WHEN** the median of an amount habit is 7
- **THEN** the suggested value SHALL be 7

### Requirement: Weekly check-in sheet shows all suggestions at once

The app SHALL collect every habit's suggestion into one sheet. The sheet SHALL show when the app is opened or resumed while no other sheet is open, at least 7 days after it was last shown, and only if there is at least one suggestion. When there is nothing to suggest, the 7-day clock SHALL NOT restart. Each card SHALL show:
- the habit's icon and name;
- the reason;
- the last 14 days as met / partial / missed marks;
- the current and suggested value;
- Not now and Apply actions.

The sheet SHALL offer Apply all, and a close action that records nothing.

#### Scenario: Several suggestions

- **WHEN** three habits have suggestions and the sheet was last shown 8 days ago
- **THEN** one sheet SHALL show three cards

#### Scenario: Nothing to suggest

- **WHEN** no habit has a suggestion on an app open
- **THEN** no sheet SHALL show and the last-shown date SHALL NOT change

#### Scenario: Too soon

- **WHEN** the sheet was shown 3 days ago and suggestions exist
- **THEN** the sheet SHALL NOT show

### Requirement: Card actions, cooldowns and undo

Apply SHALL set the habit's usual goal to the suggested value and start a 14-day cooldown for both directions for that habit. Not now SHALL start a 14-day cooldown for that direction only. A habit SHALL NOT get a suggestion in a direction while that direction is in cooldown. Undo on a card SHALL reverse its action while the sheet is open. Closing the sheet SHALL NOT start any cooldown. Cooldowns SHALL survive an app restart.

#### Scenario: Not now on a lower suggestion

- **WHEN** the user taps Not now on a lower suggestion for Reading
- **THEN** Reading SHALL NOT get a lower suggestion for 14 days, and a raise suggestion SHALL still be possible

#### Scenario: Undo an apply

- **WHEN** the user applies 30 → 20 min and then taps Undo before closing the sheet
- **THEN** the goal SHALL be 30 min again and no cooldown SHALL remain

#### Scenario: Apply all

- **WHEN** the user taps Apply all with two cards still open
- **THEN** both suggestions SHALL be applied, each with its cooldown
