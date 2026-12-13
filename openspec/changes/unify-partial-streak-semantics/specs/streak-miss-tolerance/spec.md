## ADDED Requirements

### Requirement: A streak tolerates a fixed number of consecutive misses

A streak SHALL survive up to `kStreakMissTolerance` consecutive misses and break on the next one. The constant SHALL be the single source of that number for every streak walk in the codebase — the perfect-days current-streak walk, the perfect-days longest-streak walk, the per-habit streak walk, and the per-habit longest-streak walk. No walk may hardcode the tolerance or the break threshold.

#### Scenario: Misses within tolerance

- **WHEN** a run is interrupted by exactly `kStreakMissTolerance` consecutive misses
- **THEN** the run survives and continues across them

#### Scenario: Tolerance exceeded

- **WHEN** a run is interrupted by `kStreakMissTolerance + 1` consecutive misses
- **THEN** the run breaks

#### Scenario: One constant

- **WHEN** the value of `kStreakMissTolerance` is changed
- **THEN** every streak walk changes with it, and no walk retains an independent threshold

### Requirement: Only completion resets miss tolerance

A day SHALL reset a streak's miss tolerance to its full budget only when it is a completion — a perfect day for the perfect-days streak, or a completed habit for a per-habit streak. No other classification of day resets tolerance.

This rule SHALL be identical for the perfect-days streak and for per-habit streaks.

#### Scenario: Completion resets tolerance

- **WHEN** a completion follows one or more misses
- **THEN** tolerance returns to its full budget, so a later miss starts counting from zero again

#### Scenario: Perfect-days and per-habit agree

- **WHEN** the same sequence of day classifications is evaluated by the perfect-days walk and by the per-habit walk
- **THEN** both break the run at the same point

### Requirement: Partial progress is neutral

A day on which progress was logged but the requirement was not met SHALL be neutral: it neither extends the streak, nor consumes miss tolerance, nor resets it. For the perfect-days streak this is a day where every required habit has some progress but not all are complete; for a per-habit streak it is a habit with a logged amount or duration below its target.

A streak SHALL NOT survive indefinitely on partial progress alone. Partial days defer a break without ever clearing the misses that preceded them.

#### Scenario: Partial does not break a run

- **WHEN** a partial day falls inside a run with tolerance remaining
- **THEN** the run continues

#### Scenario: Partial does not reset tolerance

- **WHEN** a history reads `complete, miss, partial, miss` from oldest to newest
- **THEN** two misses are counted as spent, and one further miss breaks the run

#### Scenario: Alternating misses and partial progress breaks the run

- **WHEN** a history reads `complete, miss, partial, miss, partial, miss`
- **THEN** the run breaks on the third miss, because the partial days between them never restored tolerance

#### Scenario: Partial progress alone spends nothing

- **WHEN** a run is followed only by partial days and no misses
- **THEN** the run survives with its tolerance untouched

#### Scenario: Habits with no tracking type are unaffected

- **WHEN** a habit has no amount or duration target, so it can only be complete or not
- **THEN** no day of that habit is ever classified partial, and its streak computes exactly as it did before this rule

### Requirement: Days the requirement does not apply are neutral

A day on which nothing was required SHALL be neutral in the same way partial progress is: it neither extends the streak, nor consumes tolerance, nor resets it. For the perfect-days streak this is a day with no required habits; for a per-habit streak it is a day the habit was not scheduled and logged no progress.

#### Scenario: Unscheduled day inside a run

- **WHEN** a habit is not scheduled on a day and logged no progress on it
- **THEN** that day is skipped entirely and the habit's tolerance is unchanged

#### Scenario: Unscheduled day does not rescue spent tolerance

- **WHEN** a habit's history reads `complete, miss, unscheduled, miss`
- **THEN** two misses are counted as spent, exactly as if the unscheduled day were absent

### Requirement: Tolerance changes apply retroactively

Streak values SHALL be derived from stored day history on every recalculation rather than accumulated incrementally, so a change to the tolerance rules takes effect across a user's entire history the next time streaks are recalculated. No stored streak value may be grandfathered under a superseded rule.

#### Scenario: Existing streak recomputed under a changed rule

- **WHEN** the tolerance rules change and `assignStreaks` next runs
- **THEN** every habit's `streak` reflects the new rules applied to its full history, including history recorded before the change

#### Scenario: Longest streak is not lowered by ordinary recalculation

- **WHEN** `assignStreaks` computes a current streak lower than the stored longest streak
- **THEN** the stored longest streak is left intact, because the ordinary path only ever raises it
