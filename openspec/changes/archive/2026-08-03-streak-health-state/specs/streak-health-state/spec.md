## ADDED Requirements

### Requirement: Perfect-days tail-miss count is exposed

The perfect-days streak computation SHALL expose, alongside the streak number, the count of consecutive misses between the present and the most recent perfect day ("tail misses"). Because miss tolerance resets on every perfect day, the exposed value MUST be the count accumulated before the first perfect day is encountered when walking the day history newest to oldest — not the tolerance state remaining at the end of the walk.

Neutral days (`DayCompletionStatus.partial` and `DayCompletionStatus.none`) SHALL NOT increment or reset the tail-miss count, matching existing streak semantics.

#### Scenario: Most recent day is perfect

- **WHEN** the newest tracked day before today is `perfect`
- **THEN** the tail-miss count is `0`

#### Scenario: One miss since the last perfect day

- **WHEN** the day history ends `... perfect, miss`
- **THEN** the tail-miss count is `1`

#### Scenario: Neutral day between two misses

- **WHEN** the day history ends `... perfect, miss, partial, miss`
- **THEN** the tail-miss count is `2`, because `partial` neither increments nor resets it

#### Scenario: Perfect day earlier in history does not lower the count

- **WHEN** the day history ends `... perfect, perfect, miss, miss`
- **THEN** the tail-miss count is `2` and not the tolerance state left over from the older perfect days

#### Scenario: Tolerance exhausted

- **WHEN** the day history ends with three consecutive misses
- **THEN** the streak is `0` and the tail-miss count is `3`

### Requirement: Per-habit consecutive-miss count is retained

`HabitProvider.assignStreaks` SHALL retain, for each habit, the misses accumulated between the present and the most recent day that reset that habit's miss tolerance, in an in-memory map keyed by habit id and exposed through a public accessor. The value MUST NOT be persisted to Hive, added to the `Habit` model, or included in backup or sync payloads.

As with the perfect-days walk, the retained value MUST be frozen once a tolerance-resetting day is reached. The `consecutiveMisses` variable as it stands at the end of the walk describes the oldest stretch of history, because it resets on every completion, and MUST NOT be used.

While per-habit semantics remain divergent, the days that reset tolerance are completion **and** partial progress, matching what actually breaks a per-habit streak today. Unifying those semantics is deferred; when it lands, the reset condition and the freeze condition move together.

The map SHALL be refreshed on every `assignStreaks` invocation, including the single-habit form, and SHALL be populated on app start via the existing call path.

#### Scenario: Full recalculation

- **WHEN** `assignStreaks()` runs with no habit id
- **THEN** every habit's entry in the map is replaced with its freshly computed tail-miss count

#### Scenario: Completions more recent than the misses

- **WHEN** a habit's history is `miss, miss, completed, completed` from oldest to newest
- **THEN** the retained value is `0`, not the `2` that the raw `consecutiveMisses` variable holds when the walk ends

#### Scenario: Misses since the last completion

- **WHEN** a habit's history ends `completed, miss, miss`
- **THEN** the retained value is `2`

#### Scenario: Single-habit recalculation

- **WHEN** `assignStreaks(habitId)` runs for one habit
- **THEN** only that habit's entry is replaced and other habits' entries are left intact

#### Scenario: Habit with no entry

- **WHEN** a habit id has no entry in the map
- **THEN** the accessor returns `0` rather than throwing

#### Scenario: Value is not persisted

- **WHEN** the app is restarted
- **THEN** the map is rebuilt from day history and no new field appears in the Hive box or in backup payloads

### Requirement: Streak health state is derived from misses and today's live status

A streak health state SHALL be derived as a function of the tail-miss count, today's live completion status, and whether the streak is greater than zero. The state MUST reflect activity logged today, so that a user who has already secured the day is not shown a warning for the rest of it.

The states are:

| Tail misses | Today | State |
|---|---|---|
| any | streak is `0` | `dormant` |
| `0` | any | `healthy` |
| `1` | perfect | `healthy` |
| `1` | not perfect | `fading` |
| `2` | perfect | `healthy` |
| `2` | not perfect | `critical` |

#### Scenario: Full slack remaining

- **WHEN** the tail-miss count is `0` and the streak is greater than `0`
- **THEN** the state is `healthy`, regardless of today's status

#### Scenario: One miss and today not yet secured

- **WHEN** the tail-miss count is `1`, today is not perfect, and the streak is greater than `0`
- **THEN** the state is `fading`

#### Scenario: Two misses and today not yet secured

- **WHEN** the tail-miss count is `2`, today is not perfect, and the streak is greater than `0`
- **THEN** the state is `critical`

#### Scenario: Today completed clears the warning

- **WHEN** the tail-miss count is `2` and every required habit for today becomes completed or skipped
- **THEN** the state changes to `healthy` within the same session, without waiting for the day to roll over

#### Scenario: Partial progress does not clear the warning

- **WHEN** the tail-miss count is `2` and today is `partial` (every required habit has some progress but not all are complete)
- **THEN** the state remains `critical`, because only a perfect day resets miss tolerance

#### Scenario: No streak to protect

- **WHEN** the streak is `0`
- **THEN** the state is `dormant` regardless of the tail-miss count

### Requirement: Perfect-days streak widget renders the health state

`NewPerfectDaysStreak` SHALL render a distinct appearance per health state:

- `healthy` — existing flame treatment (`streak.svg`) and orange gradient.
- `fading` — `streak-fade.svg`.
- `critical` — `ice-over.svg` layered over `streak.svg`, with `ice-left.svg` positioned below and to the left of the overlay.
- `dormant` — the widget renders nothing.

Colour treatment per state is a presentation detail resolved during implementation and is not constrained by this specification beyond the asset composition above.

#### Scenario: Healthy streak

- **WHEN** the state is `healthy`
- **THEN** the widget shows the flame artwork and orange gradient unchanged from current behaviour

#### Scenario: Fading streak

- **WHEN** the state is `fading`
- **THEN** the widget shows `streak-fade.svg` in place of the flame

#### Scenario: Critical streak

- **WHEN** the state is `critical`
- **THEN** the widget composites `ice-over.svg` over `streak.svg` with `ice-left.svg` below-left of it

#### Scenario: No streak

- **WHEN** the state is `dormant`
- **THEN** the widget returns an empty box, preserving current zero-streak behaviour

### Requirement: Supporting copy varies by state and by today's progress

The widget's supporting line SHALL be selected by health state, and within the `fading` and `critical` states SHALL be further selected by whether today has no progress logged or partial progress. The message softens when the user logs progress, so the tolerance rule is conveyed through the copy itself rather than through a separate explanation.

Copy SHALL be drawn from per-state pools mirroring the existing `streakPraiseOptions` structure. Every string MUST be localized and its ARB keys appended at the end of each ARB file.

#### Scenario: Healthy state

- **WHEN** the state is `healthy`
- **THEN** the supporting line is drawn from the existing praise pool

#### Scenario: Fading with nothing logged today

- **WHEN** the state is `fading` and today has no progress on any required habit
- **THEN** the supporting line is drawn from the fading pool, conveying that the streak is slipping

#### Scenario: Fading with partial progress today

- **WHEN** the state is `fading` and today is `partial`
- **THEN** the supporting line prompts the user to finish, in a softer register than the no-progress copy

#### Scenario: Critical with nothing logged today

- **WHEN** the state is `critical` and today has no progress on any required habit
- **THEN** the supporting line conveys that this is the last chance to save the streak

#### Scenario: Critical with partial progress today

- **WHEN** the state is `critical` and today is `partial`
- **THEN** the supporting line prompts the user to finish today to increase the streak, and MUST NOT claim the streak is about to be lost, because partial progress has already prevented the break

### Requirement: Copy selection is cached per state and locale

The randomly selected supporting line SHALL be cached on a key comprising both the health state and the active locale. A change in health state during a session MUST cause a new line to be selected rather than reusing the line cached for the previous state.

#### Scenario: State changes within a session

- **WHEN** the state changes from `critical` to `healthy` because the user completed today's habits
- **THEN** a line from the healthy pool is selected and displayed, not the previously cached critical line

#### Scenario: Locale changes within a session

- **WHEN** the active locale changes
- **THEN** a line is re-selected in the new locale

#### Scenario: Rebuild with unchanged state and locale

- **WHEN** the widget rebuilds and neither the state nor the locale has changed
- **THEN** the same line is shown, avoiding text that flickers between rebuilds

### Requirement: Perfect-days streak number reflects today optimistically

The number shown by `NewPerfectDaysStreak` SHALL be incremented by one when today is perfect and the stored streak is greater than zero, mirroring the optimistic increment `StreakBadge` already applies. The increment MUST NOT be applied when the stored streak is zero, so a first perfect day does not cause the widget to appear mid-day; that streak becomes visible when the day rolls over.

#### Scenario: Existing streak, today completed

- **WHEN** the stored streak is `18` and today becomes perfect
- **THEN** the widget displays `19`

#### Scenario: Existing streak, today not completed

- **WHEN** the stored streak is `18` and today is not perfect
- **THEN** the widget displays `18`

#### Scenario: First perfect day from a zero streak

- **WHEN** the stored streak is `0` and today becomes perfect
- **THEN** the widget remains hidden and no streak celebration is shown, and the streak of `1` becomes visible after the day rolls over

### Requirement: Streak badge reflects the health state through its icon

`StreakBadge` SHALL vary only its icon by health state, computed from the habit's retained `consecutiveMisses` and the habit's own completion status for today. Layout, the numeric value, the existing optimistic `+1`, container colours, and the existing entry animation SHALL be unchanged. No supporting copy is added to the badge.

Health state for a habit SHALL be evaluated only on days the habit is scheduled to appear, so that a habit not due today is never presented as at risk.

#### Scenario: Habit with full slack

- **WHEN** a habit's `consecutiveMisses` is `0`
- **THEN** the badge shows the current streak icon

#### Scenario: Habit one miss in

- **WHEN** a habit's `consecutiveMisses` is `1` and it is not yet completed today
- **THEN** the badge shows the fading icon

#### Scenario: Habit two misses in

- **WHEN** a habit's `consecutiveMisses` is `2` and it is not yet completed today
- **THEN** the badge shows the frozen icon

#### Scenario: Habit completed today

- **WHEN** a habit's `consecutiveMisses` is `2` and the habit is completed today
- **THEN** the badge shows the normal streak icon

#### Scenario: Habit not scheduled today

- **WHEN** a habit is not scheduled to appear today
- **THEN** no at-risk icon is shown for it

#### Scenario: Badge layout is unaffected

- **WHEN** any health state is rendered
- **THEN** the badge's dimensions, number, and entry animation are identical to current behaviour
