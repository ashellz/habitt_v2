# Spec Delta

## MODIFIED Requirements

### Requirement: Recap contents
A recap SHALL show the habit of the month or year, most done, longest streak, completed habits, perfect days, totals, completion rate with its trend, what changed, one connection and the days. A part without enough data SHALL be left out, not shown empty.

#### Scenario: No connection
- **WHEN** there was no connection at the end of November
- **THEN** the November recap has no connection part

#### Scenario: Year
- **WHEN** the user opens the 2026 recap
- **THEN** it has the same parts in the same order, with 12 months in the trend and the best month named

#### Scenario: No amounts or time
- **WHEN** no habit tracks an amount or a duration
- **THEN** the recap has no totals

### Requirement: Streaks match the app
The longest streak SHALL be the longest one any habit reached on a day inside the period, counted from the streak's first day even if that is before the period. It SHALL follow the same rules as the streaks shown elsewhere in the app, and say when it was still going at the end of the period.

#### Scenario: Streak across two months
- **WHEN** a streak runs from 25 October to 10 November, completed every day
- **THEN** the November recap shows 17 days

#### Scenario: Longer than the month
- **WHEN** a habit reaches a streak of 71 on 30 November
- **THEN** the November recap shows 71 days and that it is still going

#### Scenario: Continued later
- **WHEN** that streak reaches 80 in December
- **THEN** the November recap still shows 71 days

## ADDED Requirements

### Requirement: Totals
A recap SHALL show for each habit that tracks an amount or a duration how much was logged in the period, with its unit, also on days the goal wasn't reached. It SHALL show the first 5 and the rest on a tap. Bedtimes and wake-up times SHALL be left out.

#### Scenario: Push-ups
- **WHEN** 1,032 push-ups were logged in November
- **THEN** the recap shows 1,032 with the habit's own unit

#### Scenario: Unit changed
- **WHEN** the habit counted pages until 10 November and chapters after
- **THEN** only the days with the current unit are added up

#### Scenario: Compared
- **WHEN** both periods can be compared and October had 860
- **THEN** the recap shows the change since October

### Requirement: Totals are not ranked
Totals SHALL show in the app's habit order. None SHALL be called the most.

#### Scenario: Steps and push-ups
- **WHEN** 200,000 steps and 1,032 push-ups were logged
- **THEN** both totals show and neither is called the most

### Requirement: Numbers count up
The totals SHALL count up when they first come into view. With reduced motion they SHALL show their final value at once.

#### Scenario: Reduced motion
- **WHEN** the system's reduced motion setting is on
- **THEN** the totals show without counting
