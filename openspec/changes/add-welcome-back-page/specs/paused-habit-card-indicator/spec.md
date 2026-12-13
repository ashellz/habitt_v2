## ADDED Requirements

### Requirement: Paused habits are visually identifiable

A paused habit appears in the all-habits list but never appears on any day. Without a visible marker a user cannot tell why a habit never shows up, and cannot find it to unpause. Habit cards SHALL therefore indicate when the habit they represent is paused.

#### Scenario: Paused habit in the all-habits list

- **WHEN** the all-habits list renders a habit whose paused state is set
- **THEN** the card displays a "Paused" indicator

#### Scenario: Active habit is unmarked

- **WHEN** the all-habits list renders a habit that is not paused
- **THEN** the card displays no paused indicator and is unchanged from its current appearance

### Requirement: Indicator placement and treatment

The paused indicator SHALL occupy the same card position already used to indicate a deleted habit, and SHALL follow that existing two-line treatment of a state label above a relative time. The habit's icon and title SHALL additionally be dimmed so that paused habits are distinguishable at a glance when scanning a grid, rather than only on close inspection. The existing "Optional" marker SHALL be unaffected.

#### Scenario: Indicator shows when the habit was paused

- **WHEN** a habit was paused three days ago
- **THEN** the card's indicator reads "Paused" above a relative time of three days ago

#### Scenario: Paused card is dimmed

- **WHEN** a paused habit card is rendered alongside active habit cards
- **THEN** the paused card's icon and title are rendered dimmed relative to the active cards

#### Scenario: Optional marker is preserved

- **WHEN** a habit that is both optional and paused is rendered
- **THEN** the card shows both the paused indicator and the existing "Optional" marker

### Requirement: Paused habits remain reorderable

Replacing the reorder handle with the paused indicator SHALL NOT prevent the user from reordering a paused habit within its category.

#### Scenario: Reordering a paused habit

- **WHEN** the user drags a paused habit card to a new position within its category
- **THEN** the reorder is applied exactly as it would be for an active habit
