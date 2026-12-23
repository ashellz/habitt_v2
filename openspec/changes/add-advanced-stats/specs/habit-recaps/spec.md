# Spec Delta

## Purpose

Sums up a month or a year in a friendly, honest way: what went well, what changed and what the days looked like, including for people who weren't there the whole time.

## ADDED Requirements

### Requirement: When a recap is available
A monthly recap SHALL be available from the first day of the next month and a yearly recap from 1 January of the next year, for as long as the days exist.

#### Scenario: First of December
- **WHEN** the user opens the app on 1 December after logging in November
- **THEN** the November recap is available

#### Scenario: Current month
- **WHEN** it is 20 November
- **THEN** there is no November recap yet

### Requirement: No recap for an unused period
A month without logged days SHALL have no recap, and neither SHALL a year with fewer than 30 logged days. Days the app filled in by itself SHALL NOT count as logged.

#### Scenario: App not opened in November
- **WHEN** nothing was logged in November and the app is opened in December
- **THEN** there is no November recap, no Home card for it, and no 0 % is shown anywhere in Insights

### Requirement: Quiet month
A month with 1 to 9 logged days SHALL get a short recap: most done, completed and the days, with a note that it is too few to compare. It SHALL NOT name a habit of the month or show rates or changes.

#### Scenario: Six logged days
- **WHEN** the user logged 6 of 30 days
- **THEN** the recap says so without blame and leaves out the comparisons

### Requirement: Recap contents
A recap SHALL show the habit of the month or year, most done, longest streak, completed habits, perfect days, completion rate with its trend, what changed, one connection and the days. A part without enough data SHALL be left out, not shown empty.

#### Scenario: No connection
- **WHEN** there was no connection at the end of November
- **THEN** the November recap has no connection part

#### Scenario: Year
- **WHEN** the user opens the 2026 recap
- **THEN** it has the same parts in the same order, with 12 months in the trend and the best month named

### Requirement: Habit of the month
The habit of the month SHALL be the one with the highest score of completion rate plus half of its improvement on the previous month. It SHALL need at least 8 planned times and a rate of at least 50 %. Optional habits SHALL be left out. For a year, 30 planned times SHALL be needed.

#### Scenario: Improvement wins
- **WHEN** Read went from 68 % to 87 % and Drink water from 94 % to 93 %
- **THEN** Read is the habit of the month

#### Scenario: Three fixed days a week
- **WHEN** Workout is planned on Monday, Wednesday and Friday
- **THEN** it can become habit of the month

#### Scenario: None qualifies
- **WHEN** no habit reaches 50 %
- **THEN** the recap leads with the number of completed habits instead

### Requirement: Any-day habits use their target
For a habit planned a number of times a week or month on any day, the rate SHALL be its completions, at most the target, out of the target. Weeks SHALL count in the period they end in.

#### Scenario: More than the target
- **WHEN** Yoga is planned 3 times a week and was done 5 times in one week
- **THEN** that week counts as 3 of 3

### Requirement: Pauses and deleted habits
Paused days SHALL NOT count as planned. Pausing a habit later SHALL NOT change recaps of earlier months. Deleted habits SHALL be left out.

#### Scenario: Paused in December
- **WHEN** Read was done in November and is paused on 5 December
- **THEN** the November recap still shows Read with the same numbers

### Requirement: Comparisons need two used periods
A comparison SHALL be shown only if both months have at least 10 logged days, or both years at least 60.

#### Scenario: First month
- **WHEN** November is the user's first month
- **THEN** the recap shows no "up from" and no "what changed"

#### Scenario: Previous month unused
- **WHEN** October has no logged days
- **THEN** November is not compared with October or with September

### Requirement: What changed
The recap SHALL list up to 3 habits whose rate moved by at least 10 points, largest first, with both rates. Lower rates SHALL be shown neutrally. An overall change under 5 points SHALL be called about the same.

#### Scenario: Small changes only
- **WHEN** no habit moved by 10 points
- **THEN** the recap says the habits stayed about the same

### Requirement: Unused months don't count against a year
Months without logged days SHALL be left out of a year's planned days and shown as empty in its trend and days.

#### Scenario: Away in August
- **WHEN** nothing was logged in August 2026
- **THEN** the yearly rates are out of the days of the other 11 months, and a note says August isn't counted

### Requirement: Streaks match the app
The longest streak SHALL be the best streak of one habit inside the period, following the same rules as the streaks shown elsewhere in the app.

#### Scenario: Streak across two months
- **WHEN** a streak runs from 25 October to 10 November
- **THEN** the November recap counts only its November part

### Requirement: Recaps follow the data
A recap SHALL be calculated from the stored days each time, so that editing a past day updates it.

#### Scenario: Forgotten day
- **WHEN** the user marks Read as done for 29 November on 3 December
- **THEN** the November recap shows one more

### Requirement: Moving between recaps
The user SHALL be able to go to the previous and next recap from a recap. Unused periods SHALL be skipped.

#### Scenario: Skipping an unused month
- **WHEN** the user goes back from September and August has no logged days
- **THEN** the July recap opens
