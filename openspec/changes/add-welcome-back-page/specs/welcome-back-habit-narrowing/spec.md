## ADDED Requirements

### Requirement: Narrowing action availability

The welcome-back page SHALL offer a secondary action that lets the user narrow down to a small set of habits. Because narrowing is only useful advice for a user carrying many habits, this action SHALL be offered only when the user has more than 4 habits that are not deleted. Paused habits SHALL be included in this count, since a returning user's paused habits are still part of what they are carrying.

#### Scenario: User has many habits

- **WHEN** the welcome-back page is presented to a user with 8 non-deleted habits
- **THEN** the "Pick a few to focus on" action is offered alongside "Start again"

#### Scenario: User has few habits

- **WHEN** the welcome-back page is presented to a user with 3 non-deleted habits
- **THEN** only the "Start again" action is offered

#### Scenario: Count includes paused habits

- **WHEN** the user has 6 non-deleted habits of which 3 are already paused
- **THEN** the "Pick a few to focus on" action is offered, because the count is 6 rather than 3

### Requirement: Focus selection sheet

Choosing to narrow down SHALL open a sheet that explains why narrowing helps and invites the user to select the habits they are confident they can complete every day, favouring the easiest ones. Habits SHALL be grouped by category, consistent with the all-habits list.

#### Scenario: Sheet explains the intent

- **WHEN** the focus selection sheet opens
- **THEN** it displays a title and description advising the user to pick a few habits they are sure they can complete daily, choosing the easiest ones

#### Scenario: Habits are grouped

- **WHEN** the focus selection sheet opens for a user whose habits span multiple categories
- **THEN** the selectable habits are grouped under their category headings

### Requirement: Selection defaults and confirmation gating

No habit SHALL be selected when the sheet opens, and the confirm action SHALL remain disabled until at least one habit is selected. This guarantees there is no path by which a user pauses every habit through inaction.

#### Scenario: Sheet opens with nothing selected

- **WHEN** the focus selection sheet opens
- **THEN** no habit is selected and the "Let's go" action is disabled

#### Scenario: First selection enables confirmation

- **WHEN** the user selects one habit
- **THEN** the "Let's go" action becomes enabled

#### Scenario: Deselecting everything disables confirmation again

- **WHEN** the user deselects the last remaining selected habit
- **THEN** the "Let's go" action becomes disabled again

### Requirement: Backing out of the sheet

The focus selection sheet SHALL provide a back affordance consistent with the app's other sheets. Leaving the sheet without confirming SHALL have no effect on any habit.

#### Scenario: User backs out after selecting habits

- **WHEN** the user selects three habits and then presses the sheet's back control
- **THEN** the sheet closes, the welcome-back page is shown again, and no habit's paused state has changed

#### Scenario: User dismisses the sheet with a system gesture

- **WHEN** the user dismisses the sheet using the platform back gesture
- **THEN** the sheet closes and no habit's paused state has changed

### Requirement: Confirming a narrowed selection

Confirming a selection SHALL pause every non-deleted habit the user did not select, leave the selected habits active, and inform the user that the remaining habits were paused and can be brought back from the Habits page.

#### Scenario: Unselected habits are paused

- **WHEN** a user with 8 active habits selects 3 and presses "Let's go"
- **THEN** the 5 unselected habits become paused
- **AND** the 3 selected habits remain active

#### Scenario: User is told what happened

- **WHEN** the user confirms a narrowed selection
- **THEN** they are informed that the unselected habits were paused and that they can be unpaused from the Habits page

#### Scenario: Already-paused habits are unaffected by selection

- **WHEN** a user selects a habit that was already paused before the absence
- **THEN** that habit becomes active

### Requirement: Batch pause

Pausing multiple habits at once SHALL notify listeners once for the whole batch rather than once per habit, so that confirming a narrowed selection does not rebuild the interface repeatedly while the dismissal animation is playing.

#### Scenario: Pausing six habits

- **WHEN** six habits are paused as the result of a single confirmed selection
- **THEN** listeners are notified once
- **AND** each paused habit's scheduled notifications are cancelled
