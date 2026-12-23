# Spec Delta

## Purpose

Shows how quickly the user returns to a habit after missing it, to make clear that a miss is normal and what counts is coming back. Part of the second release.

## ADDED Requirements

### Requirement: How returning is counted
A miss SHALL start when a planned day is not completed after a completed one, and end with the next completion. Its length SHALL be counted in planned days, over the last 180 days, leaving out paused days and months without logged days.

#### Scenario: Monday, Wednesday, Friday
- **WHEN** Workout is missed on Monday and done on Wednesday
- **THEN** the user was back the next time

#### Scenario: Pause during a miss
- **WHEN** a habit is missed and then paused
- **THEN** that miss doesn't count

#### Scenario: Still missing
- **WHEN** a habit has been missed for 2 planned days and not done since
- **THEN** it isn't counted yet, and from 3 planned days it counts as 3 or more

### Requirement: What is shown
Insights SHALL show how often the user was back the next time, after 2 and after 3 or more, adding up to 100 %. It SHALL need at least 10 counted misses.

#### Scenario: Few misses
- **WHEN** there are 6 counted misses
- **THEN** the part is not shown

#### Scenario: Any-day habits
- **WHEN** a habit has no fixed days
- **THEN** its misses are not counted

### Requirement: Slowest habit
Insights SHALL name the habit that takes longest to return to only if it has at least 5 counted misses and takes on average at least 1 planned day longer than all habits together. It SHALL be worded without blame.

#### Scenario: All about the same
- **WHEN** no habit is 1 planned day slower than the average
- **THEN** no habit is named
