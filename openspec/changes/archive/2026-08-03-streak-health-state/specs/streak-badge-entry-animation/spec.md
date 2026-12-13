## MODIFIED Requirements

### Requirement: Streak badges animate in on cold start
After the app is launched from a terminated state and habits finish loading, each visible `StreakBadge` SHALL animate in with a fade (opacity 0→1) and upward float (vertical offset 0.3→0) in sorted habit order.

#### Scenario: Cold start with habits that have streaks
- **WHEN** the app is opened from a terminated state and habits are loaded and today is the active date
- **THEN** each `StreakBadge` fades and floats in, with each subsequent habit in the sorted list delayed by 100ms relative to the previous

#### Scenario: Cold start with no streak badges visible
- **WHEN** the app is opened and no habits have active streaks
- **THEN** no entrance animation plays
