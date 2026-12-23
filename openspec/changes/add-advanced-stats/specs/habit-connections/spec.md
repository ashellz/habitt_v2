# Spec Delta

## Purpose

Shows which of the user's habits are completed together more or less often than apart, with rules strict enough that a shown connection is rarely a coincidence.

## ADDED Requirements

### Requirement: Which days are compared
The app SHALL compare two habits over the 180 days that end with the last finished month, using only days on which both were planned, neither was paused, and at least one habit of any kind was logged.

#### Scenario: Paused habit
- **WHEN** Walk was paused for two weeks
- **THEN** those two weeks don't count for any connection of Walk

#### Scenario: Days away
- **WHEN** nothing was logged for ten days
- **THEN** those ten days don't count

#### Scenario: Off-schedule completion
- **WHEN** a habit was completed on a day it wasn't planned
- **THEN** that day doesn't count for its connections

### Requirement: Only fixed schedules
The app SHALL compare only habits planned on fixed days. Habits planned a number of times a week or month on any day SHALL be left out.

#### Scenario: Three times a week, any day
- **WHEN** Yoga is planned 3 times a week without fixed days
- **THEN** Yoga is part of no connection

### Requirement: When a connection is shown
A connection from A to B SHALL be shown only with at least 28 shared days, at least 8 with and 8 without A, and a gap of at least 20 percentage points in how often B was completed. The gap SHALL point the same way in both halves of the shared days.

#### Scenario: Too few days without
- **WHEN** Walk was completed on 95 of 100 shared days
- **THEN** no connection from Walk is shown, whatever the gap

#### Scenario: Only recent
- **WHEN** the gap is +50 points in the second half and -5 in the first
- **THEN** no connection is shown

### Requirement: Protection against coincidence
A connection SHALL also pass a chance test at 1 % divided by the number of compared pairs, and its gap SHALL be at least 20 points beyond the average gap both habits have with the user's other habits.

#### Scenario: Unrelated habits
- **WHEN** 8 unrelated habits are simulated for 18 months with monthly checks
- **THEN** no more than 10 % of simulated users ever see a connection

#### Scenario: Everything moves together
- **WHEN** a habit has a gap of 25 points with every other habit
- **THEN** none of them is shown as a connection

### Requirement: Checked once a month
Connections SHALL change only when a new month starts, when past days are edited, or when a habit is changed, deleted or hidden.

#### Scenario: Within a month
- **WHEN** the user logs habits on 10 November
- **THEN** the shown connections stay the same until December

### Requirement: Order and number
Insights SHALL show the 3 connections with the largest gap. A pair SHALL appear once, in the direction with the larger gap.

#### Scenario: Both directions pass
- **WHEN** Walk to Read has a gap of 37 points and Read to Walk 37 or less
- **THEN** one card shows, from Walk to Read

### Requirement: Wording never claims a cause
A connection SHALL be worded as what happens on the same days, with both habit names unchanged, for example "On days with Walk, you complete Read more often". Less often SHALL be worded the same way and without warning colours.

#### Scenario: Negative connection
- **WHEN** Meditate is completed on 40 % of days with Workout and 73 % without
- **THEN** the card says "On days with Workout, you complete Meditate less often" with both rates

### Requirement: Connection detail
Tapping a connection SHALL open a page with both rates and the days behind them, the rates for each month, the other direction, and a note that this shows what happens together, not why.

#### Scenario: Unused month
- **WHEN** August had no logged days
- **THEN** August shows as empty in the month chart

#### Scenario: Too few days in a month
- **WHEN** a month has no shared day without Walk
- **THEN** that bar is left out instead of showing 0 %

### Requirement: Hide a connection
The user SHALL be able to hide a connection from its page, and to bring hidden ones back from Insights.

#### Scenario: Hidden
- **WHEN** the user hides Walk and Read
- **THEN** the pair disappears from Insights, habit details and new recaps on this device, and the next largest connection takes its place

#### Scenario: Restored
- **WHEN** the user chooses to show hidden connections
- **THEN** the pair can show again
