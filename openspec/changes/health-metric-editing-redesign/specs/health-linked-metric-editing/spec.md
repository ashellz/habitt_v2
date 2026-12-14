## ADDED Requirements

### Requirement: Generic Amount/Duration selector is hidden for Health-linked habits
The habit editor SHALL hide the generic Amount/Duration selector widget whenever the habit being created or edited is linked to any Health metric, regardless of which metric it is.

#### Scenario: Linking a Health metric hides the generic selector
- **WHEN** a user links a habit to any Health metric (steps, sleep, bedtime, wake time, workouts, mindfulness, active calories, or total calories)
- **THEN** the generic Amount/Duration selector widget is not rendered in the habit editor sheet

#### Scenario: Unlinking restores the generic selector
- **WHEN** a user unlinks a habit from Health by turning the "Sync with Health" toggle off
- **THEN** the generic Amount/Duration selector widget is rendered again in the habit editor sheet

### Requirement: All target-value entry for a Health-linked habit lives inside the Health widget
The Health widget SHALL be the single place where a Health-linked habit's target value(s) are entered, for every supported metric.

#### Scenario: Every metric's target entry is inside the Health widget
- **WHEN** a user links a habit to any supported Health metric
- **THEN** all controls for entering that metric's target value(s) appear inside the Health widget, and none appear elsewhere in the habit editor sheet

### Requirement: Steps and calories show an inline stepper with no amount-name field
For habits linked to the steps, active calories, or total calories metrics, the Health widget SHALL show an inline, always-visible stepper for the target value and SHALL NOT show an editable amount-name field.

#### Scenario: Steps target has no amount-name field
- **WHEN** a habit is linked to the Steps metric
- **THEN** the Health widget shows an inline stepper for the step target and no amount-name input is shown

#### Scenario: Calories target has no amount-name field
- **WHEN** a habit is linked to the Active Calories or Total Calories metric
- **THEN** the Health widget shows an inline stepper for the calorie target and no amount-name input is shown

### Requirement: Steps and calories unit label pluralizes automatically
The unit label shown next to the steps/calories stepper SHALL be singular when the target value is exactly 1 and plural otherwise, without requiring user input.

#### Scenario: Target value of one shows singular unit
- **WHEN** the step or calorie target value is set to 1
- **THEN** the displayed unit is the singular form ("step" or "calorie")

#### Scenario: Target value other than one shows plural unit
- **WHEN** the step or calorie target value is set to any value other than 1
- **THEN** the displayed unit is the plural form ("steps" or "calories")

### Requirement: Health widget in the habit editor never displays logged session progress
The Health widget, when shown inside the habit creation/editing sheet, SHALL NOT display a list of individual Health sessions (e.g. logged workouts) or any other current-progress information — it is for configuring the habit's target only.

#### Scenario: Workouts habit editor shows no session list
- **WHEN** a user edits a habit linked to the Workouts metric that already has one or more logged sessions for today
- **THEN** the Health widget in the habit editor does not display those sessions or any per-session details
