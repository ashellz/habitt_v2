## ADDED Requirements

### Requirement: Bedtime and wake-time entry uses the app's own wheel time picker
The habit editor SHALL use the app's in-house wheel time-of-day picker (the same component used for habit notification times) for entering bedtime and wake-time targets, instead of the operating system's native time picker.

#### Scenario: Bedtime target opens the in-app wheel picker
- **WHEN** a user taps the bedtime target row in the Health widget
- **THEN** the app's own wheel time picker is shown, not the OS-native time picker

#### Scenario: Wake-time target opens the in-app wheel picker
- **WHEN** a user taps the wake-time target row in the Health widget
- **THEN** the app's own wheel time picker is shown, not the OS-native time picker

### Requirement: Sleep tolerance description explains sleeping over the goal is fine
The description shown alongside the sleep tolerance selector SHALL communicate that sleeping longer than the target duration still counts as meeting the goal.

#### Scenario: Sleep description mentions oversleeping is fine
- **WHEN** a user views the tolerance section for a habit linked to the Sleep metric
- **THEN** the description text explains that sleeping more than the target duration is still acceptable

### Requirement: Bedtime tolerance description explains going to bed earlier is fine
The description shown alongside the bedtime tolerance selector SHALL communicate that going to bed earlier than the target time still counts as meeting the goal.

#### Scenario: Bedtime description mentions going to bed earlier is fine
- **WHEN** a user views the tolerance section for a habit linked to the Bedtime metric
- **THEN** the description text explains that going to bed earlier than the target time is still acceptable

### Requirement: Wake-time tolerance description explains waking earlier is fine
The description shown alongside the wake-time tolerance selector SHALL communicate that waking up earlier than the target time still counts as meeting the goal.

#### Scenario: Wake-time description mentions waking earlier is fine
- **WHEN** a user views the tolerance section for a habit linked to the Wake Time metric
- **THEN** the description text explains that waking up earlier than the target time is still acceptable
