# Spec Delta

## MODIFIED Requirements

### Requirement: What is shown
Insights SHALL show how the user comes back after a miss for a single habit, where it explains a suggestion: under slipping, or with the offer of a nudge. It SHALL need at least 5 counted misses of that habit.

#### Scenario: Few misses
- **WHEN** the habit has 4 counted misses
- **THEN** nothing about coming back is shown for it

#### Scenario: Any-day habits
- **WHEN** a habit has no fixed days
- **THEN** its misses are not counted

## REMOVED Requirements

### Requirement: Slowest habit
**Reason**: Naming the slowest habit gave the user nothing to do. The nudge offer now names the habits where coming back takes long.
**Migration**: None. Nothing was stored.
