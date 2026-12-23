# Spec Delta

## Purpose

Tells the user where a habit is heading if they carry on as they have, as an honest range instead of a promise. Part of the second release.

## ADDED Requirements

### Requirement: Month forecast as a range
Insights SHALL show for one habit the likely number of completions this month as a range, based on the last 56 days, together with that basis. It SHALL never show a single exact number.

#### Scenario: Start of the month
- **WHEN** Read was completed on about 84 % of its planned days in the last 56 days
- **THEN** Insights shows a range of days out of the month's planned days

#### Scenario: During the month
- **WHEN** 10 days of the month have passed
- **THEN** the range contains what is already done plus a range for the remaining planned days

### Requirement: Which habit is forecast
The forecast SHALL be for the last habit of the month, or the most completed eligible habit if there is none. A habit SHALL need a fixed schedule, not be paused, and have at least 28 planned days in the last 56.

#### Scenario: No eligible habit
- **WHEN** no habit has 28 planned days
- **THEN** the forecast part is not shown

#### Scenario: Range too wide
- **WHEN** the range covers more than half of the month's planned days
- **THEN** the forecast part is not shown

### Requirement: Forecasts are reliable
In simulated histories with a steady completion rate, the actual result SHALL fall inside the shown range in at least 75 % of cases.

#### Scenario: Checked in a test
- **WHEN** 1,000 simulated months are forecast from the 56 days before them
- **THEN** at least 750 results are inside their range

### Requirement: Next streak milestone
Insights SHALL name the habit that can reach its next streak milestone soonest, with the date, if that is within 31 days. The text SHALL say it could be reached.

#### Scenario: Two weeks
- **WHEN** Drink water has a streak of 1 on 30 November and is planned every day
- **THEN** Insights can say it could reach 14 days in a row on 13 December

#### Scenario: Streak broken
- **WHEN** no habit has a running streak
- **THEN** no milestone is shown
