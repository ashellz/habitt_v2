## ADDED Requirements

### Requirement: Workout habits show a workout-type selector defaulting to Any
For a habit linked to the Workouts metric, the Health widget SHALL show a workout-type selector below the target-entry widget, defaulting to "Any" (matching every workout type) when no specific type has been chosen.

#### Scenario: New workout habit defaults to Any
- **WHEN** a user links a new habit to the Workouts metric
- **THEN** the workout-type selector shows "Any" and no specific workout type is set

#### Scenario: Workout-type selector is not shown for other metrics
- **WHEN** a habit is linked to a Health metric other than Workouts
- **THEN** the workout-type selector is not shown

### Requirement: Tapping the workout-type selector opens a picker sheet
Tapping the workout-type selector SHALL open a sheet listing "Any" plus every supported workout type, allowing the user to pick exactly one.

#### Scenario: Picking a specific workout type
- **WHEN** a user taps the workout-type selector and selects "Running"
- **THEN** the sheet closes and the workout-type selector now shows "Running"

#### Scenario: Picking Any clears a specific workout type
- **WHEN** a user taps the workout-type selector while a specific type is selected and chooses "Any"
- **THEN** the sheet closes and the workout-type selector shows "Any", matching every workout type again

### Requirement: Selecting a specific workout type locks the amount label to that type
When the habit's tracking type is Amount and a specific workout type is selected, the habit's amount label SHALL be set to that workout type's singular/plural noun pair (e.g. "run"/"runs" for Running), resolved to singular or plural based on the current target value.

#### Scenario: Selecting Running in Amount mode sets the label to run/runs
- **WHEN** a habit's tracking type is Amount and the user selects "Running" from the workout-type selector
- **THEN** the amount label becomes "run" if the target value is 1, or "runs" otherwise

#### Scenario: Selecting Any in Amount mode uses the generic workout label
- **WHEN** a habit's tracking type is Amount and the user selects "Any" from the workout-type selector
- **THEN** the amount label becomes "workout" if the target value is 1, or "workouts" otherwise
