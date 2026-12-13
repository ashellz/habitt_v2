## ADDED Requirements

### Requirement: First-time linking a metric seeds a sensible default target value
When a habit is linked to a Health metric for the first time (its target value is still unset), the system SHALL seed the target value with a default appropriate to that metric, without requiring the user to enter one manually.

#### Scenario: Steps default
- **WHEN** a user links a new habit to the Steps metric and no target has been set yet
- **THEN** the step target is seeded to 6,000

#### Scenario: Active calories default
- **WHEN** a user links a new habit to the Active Calories metric and no target has been set yet
- **THEN** the active-calorie target is seeded to 230

#### Scenario: Total calories default
- **WHEN** a user links a new habit to the Total Calories metric and no target has been set yet
- **THEN** the total-calorie target is seeded to 2,100

#### Scenario: Sleep default
- **WHEN** a user links a new habit to the Sleep metric and no target has been set yet
- **THEN** the sleep target is seeded to 8 hours

#### Scenario: Bedtime default
- **WHEN** a user links a new habit to the Bedtime metric and no target has been set yet
- **THEN** the target bedtime is seeded to 22:00

#### Scenario: Wake time default
- **WHEN** a user links a new habit to the Wake Time metric and no target has been set yet
- **THEN** the target wake time is seeded to 07:00

### Requirement: Sleep default tolerance is Regular
When a habit is linked to the Sleep metric for the first time (its tolerance has not been set yet), the system SHALL seed the tolerance to the "Regular" preset.

#### Scenario: Sleep tolerance defaults to Regular
- **WHEN** a user links a new habit to the Sleep metric and no tolerance has been set yet
- **THEN** the tolerance strictness is seeded to "Regular"

### Requirement: Defaults never overwrite an already-set value
Seeding a default SHALL only happen when the relevant value is still at its unset state; it SHALL NOT overwrite a value the user has already entered or that was loaded from a previously saved habit.

#### Scenario: Editing an existing linked habit keeps its saved target
- **WHEN** a user opens the editor for an existing habit already linked to a Health metric with a previously saved target value
- **THEN** the displayed target value is the habit's saved value, not the metric's default

#### Scenario: Changing the target after linking is preserved
- **WHEN** a user links a habit to a Health metric, the default target is seeded, and the user then changes the target value
- **THEN** the user's entered value is used and is not reset back to the default
