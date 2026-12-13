## ADDED Requirements

### Requirement: Duration is stored in seconds

The system SHALL store a duration-tracked habit's target (`duration`) and
progress (`durationCompleted`) as integer **seconds**. All computation and
display that derives from these fields (progress rings, target labels,
completion checks, duration-derived stats and insight text) SHALL interpret the
values as seconds.

#### Scenario: A 30-minute target is stored as 1800

- **WHEN** a habit is configured with a 30-minute duration target
- **THEN** its stored `duration` value is `1800`

#### Scenario: Completion check uses seconds

- **WHEN** `durationCompleted` reaches or exceeds `duration`
- **THEN** the habit is marked completed
- **AND** the comparison is performed in seconds without any minutes rounding

### Requirement: One-time minutes-to-seconds local migration

The system SHALL perform a one-time migration that converts all existing
minutes-era `duration` and `durationCompleted` values — on every habit in the
habits box and on every habit copy embedded in every `Day` snapshot — to seconds
by multiplying by 60. The migration SHALL be guarded by a persisted data-version
marker so it runs exactly once per install, and SHALL be safe to re-run after an
interruption without multiplying already-converted values a second time.

#### Scenario: Legacy data is converted on first launch of the seconds build

- **WHEN** the app first launches after updating to the seconds-era build with a stored data version below the seconds version
- **THEN** every habit's `duration` and `durationCompleted` is multiplied by 60
- **AND** every embedded habit copy inside every `Day` snapshot is multiplied by 60
- **AND** the persisted data version is set to the seconds version as the final step

#### Scenario: Migration does not run twice

- **WHEN** the app launches again with the persisted data version already at the seconds version
- **THEN** no duration values are multiplied

#### Scenario: Interrupted migration re-runs without compounding

- **WHEN** the migration is interrupted before the data-version flag is set and the app relaunches
- **THEN** the migration re-derives converted values from the original minutes values rather than compounding a prior partial conversion
- **AND** the final stored values equal the correct seconds values

### Requirement: Log Progress duration input supports seconds

The Log Progress dialog's duration input SHALL allow entering progress with
seconds granularity (hours, minutes, and seconds), and SHALL persist the entered
value in seconds.

#### Scenario: User logs 12 minutes 30 seconds

- **WHEN** the user selects 0 hours, 12 minutes, 30 seconds and saves
- **THEN** the habit's `durationCompleted` is stored as `750`
