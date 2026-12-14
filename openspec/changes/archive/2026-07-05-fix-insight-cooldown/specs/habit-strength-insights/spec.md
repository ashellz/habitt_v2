## ADDED Requirements

### Requirement: Lower-target insight requires a sustained lapse

The lower-target (startSmall) insight SHALL be surfaced only when the habit shows both a recent strength drop above the existing threshold AND was not completed on its two most recent concluded scheduled days. A single missed or under-target day SHALL NOT be sufficient to surface the insight.

"Not completed" means the day's normalized daily value is below 1.0 (i.e., the target was not reached), which covers both full misses and partial under-target days. The two most recent *concluded* scheduled days are used, so an in-progress incomplete "today" (which is excluded from the strength series until completed) does not count toward the gate.

#### Scenario: Single off-day does not trigger lower-target

- **WHEN** a habit's recent strength drop exceeds the drop threshold but only the single most recent concluded scheduled day was not completed (the day before it was completed)
- **THEN** the lower-target insight SHALL NOT be surfaced

#### Scenario: Two consecutive not-completed days trigger lower-target

- **WHEN** a habit's recent strength drop exceeds the drop threshold AND the two most recent concluded scheduled days were both not completed (daily value below 1.0)
- **THEN** the lower-target insight SHALL be surfaced

#### Scenario: Two consecutive lapses without a qualifying drop stay quiet

- **WHEN** the two most recent concluded scheduled days were not completed but the recent strength drop does not exceed the drop threshold
- **THEN** the lower-target insight SHALL NOT be surfaced

#### Scenario: Insufficient history

- **WHEN** the habit has fewer than two concluded scheduled days recorded
- **THEN** the lower-target insight SHALL NOT be surfaced

### Requirement: Applying a recommendation starts a cooldown

When the user applies any insight recommendation for a habit — a target increase, a target decrease, or the optional→required "level up" — the app SHALL suppress all insight sheets for that habit for 7 days from the moment of applying. The cooldown SHALL be persisted so it survives an app restart.

The cooldown reuses the existing per-habit snooze field and therefore suppresses every insight type for that habit during the window, so the strength signal can re-settle against the newly applied target.

#### Scenario: No repeat increase the next day

- **WHEN** the user applies a target-increase recommendation and completes the newly raised target
- **THEN** no insight sheet SHALL be surfaced for that habit for 7 days, so the "increase again" prompt does not reappear the next day

#### Scenario: Cooldown suppresses the opposite direction too

- **WHEN** the user applies a target change and the habit's strength subsequently drops within the 7-day window
- **THEN** the lower-target insight SHALL NOT be surfaced until the cooldown expires

#### Scenario: Cooldown persists across restart

- **WHEN** the user applies a recommendation and then restarts the app within the 7-day window
- **THEN** the habit's cooldown SHALL still be in effect and no insight sheet SHALL be surfaced for it

### Requirement: The "Later" snooze persists

When the user dismisses an insight sheet with the "Later" action, the resulting snooze SHALL be persisted so it survives an app restart, consistent with the apply cooldown.

#### Scenario: Later snooze survives restart

- **WHEN** the user taps "Later" on an insight sheet and then restarts the app within the snooze window
- **THEN** the habit's snooze SHALL still be in effect and the insight SHALL NOT be re-surfaced until it expires
