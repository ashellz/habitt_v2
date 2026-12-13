## MODIFIED Requirements

### Requirement: Per-habit consecutive-miss count is retained

`HabitProvider.assignStreaks` SHALL retain, for each habit, the misses accumulated between the present and the most recent day that reset that habit's miss tolerance, in an in-memory map keyed by habit id and exposed through a public accessor. The value MUST NOT be persisted to Hive, added to the `Habit` model, or included in backup or sync payloads.

As with the perfect-days walk, the retained value MUST be frozen once a tolerance-resetting day is reached. The `consecutiveMisses` variable as it stands at the end of the walk describes the oldest stretch of history, because it resets on every completion, and MUST NOT be used.

Completion is the only day that resets tolerance, and therefore the only day that freezes the tail. Partial progress is neutral: it neither counts toward the tail nor settles it, so misses on either side of a partial day accumulate into the same tail.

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

#### Scenario: Partial progress between misses

- **WHEN** a habit's history ends `completed, miss, partial, miss`
- **THEN** the retained value is `2`, because the partial day neither counted toward the tail nor settled it

#### Scenario: Partial progress after a completion

- **WHEN** a habit's history ends `completed, partial`
- **THEN** the retained value is `0`

#### Scenario: Single-habit recalculation

- **WHEN** `assignStreaks(habitId)` runs for one habit
- **THEN** only that habit's entry is replaced and other habits' entries are left intact

#### Scenario: Habit with no entry

- **WHEN** a habit id has no entry in the map
- **THEN** the accessor returns `0` rather than throwing

#### Scenario: Value is not persisted

- **WHEN** the app is restarted
- **THEN** the map is rebuilt from day history and no new field appears in the Hive box or in backup payloads
