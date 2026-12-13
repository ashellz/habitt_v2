## ADDED Requirements

### Requirement: Workout and mindfulness habits let the user choose Amount or Duration tracking, for every workout-type filter
For habits linked to the Workouts or Mindfulness metric, the system SHALL allow the user to choose between Amount tracking (a count of sessions) and Duration tracking (total time), regardless of which workout-type filter (including "Any") is selected.

#### Scenario: Amount mode available for a filtered workout habit
- **WHEN** a habit is linked to the Workouts metric with a specific workout-type filter (e.g. "Running")
- **THEN** the user can choose Amount tracking, and the target is a count of matching sessions

#### Scenario: Amount mode available for an unfiltered ("Any") workout habit
- **WHEN** a habit is linked to the Workouts metric with the "Any" workout-type filter
- **THEN** the user can choose Amount tracking, and the target is a count of any workout session

### Requirement: Health sync applies a workout/mindfulness habit's synced value to the field matching its chosen tracking type
When syncing a Health value into a habit linked to the Workouts or Mindfulness metric, the system SHALL apply the synced value to the habit's amount-completed field when the habit's tracking type is Amount, and to the duration-completed field when the habit's tracking type is Duration — based on the habit's own chosen tracking type, not the metric's default tracking type.

#### Scenario: Amount-mode workout habit syncs session count into amount-completed
- **WHEN** a habit linked to the Workouts metric has tracking type Amount and Health sync runs for the day
- **THEN** the number of matching workout sessions for that day is written into the habit's amount-completed value

#### Scenario: Duration-mode workout habit syncs total minutes into duration-completed
- **WHEN** a habit linked to the Workouts metric has tracking type Duration and Health sync runs for the day
- **THEN** the summed duration of matching workout sessions for that day is written into the habit's duration-completed value

#### Scenario: Amount-mode mindfulness habit syncs session count into amount-completed
- **WHEN** a habit linked to the Mindfulness metric has tracking type Amount and Health sync runs for the day
- **THEN** the number of mindfulness sessions for that day is written into the habit's amount-completed value

### Requirement: A workout or mindfulness habit with no target completes on any logged session
For a habit linked to the Workouts or Mindfulness metric whose relevant target (amount, in Amount mode, or duration, in Duration mode) is 0, the system SHALL mark the habit complete for the day if and only if at least one matching Health session was logged that day, instead of treating a 0 target as always satisfied.

#### Scenario: No target and no sessions leaves the habit incomplete
- **WHEN** a habit linked to the Workouts metric has a target of 0 and Health sync finds no matching sessions for the day
- **THEN** the habit is not marked complete

#### Scenario: No target and at least one session completes the habit
- **WHEN** a habit linked to the Workouts metric has a target of 0 and Health sync finds one or more matching sessions for the day
- **THEN** the habit is marked complete

#### Scenario: A nonzero target is unaffected by this rule
- **WHEN** a habit linked to the Workouts metric has a nonzero target
- **THEN** completion is determined by comparing the synced value against that target, as it is today
