# Spec Delta

## Purpose

Turns what Insights finds into one thing to work on at a time, and shows afterwards whether it made a difference.

## ADDED Requirements

### Requirement: One suggestion a week
While no focus is running, Insights SHALL suggest at most one focus, chosen each Monday from the driver and a slipping habit, in that order. A slipping habit with an open goal suggestion, or with a weekday to take off, SHALL NOT be suggested as a focus, because it has a direct fix. The suggestion SHALL give its reason in numbers.

#### Scenario: Driver with room to grow
- **WHEN** Push-ups is the driver and is completed on 60 % of its days
- **THEN** Push-ups is suggested

#### Scenario: Driver already done nearly always
- **WHEN** the driver is completed on at least 85 % of its days
- **THEN** the next candidate is suggested

#### Scenario: Goal too high
- **WHEN** Meditation is slipping and has a suggestion to lower its goal
- **THEN** only the goal suggestion shows, and Meditation is not suggested as a focus

#### Scenario: Nothing found
- **WHEN** there is no candidate and no other finding
- **THEN** the page says that nothing needs work this week and suggests nothing

### Requirement: Starting, changing and stopping
A focus SHALL start when the user picks it and run for 14 days. Only one SHALL run at a time. The user SHALL be able to stop it at any time. While it runs, Insights SHALL show the days so far as done, partly done or missed. A partly done day SHALL NOT count as done.

#### Scenario: Running
- **WHEN** 5 days of the focus have passed
- **THEN** Insights shows those days and how many are left

#### Scenario: Habit paused or deleted
- **WHEN** the focus habit is paused or deleted
- **THEN** the focus ends without a result

### Requirement: Not now
"Not now" SHALL hide a suggestion for that habit and reason for 4 weeks.

#### Scenario: Other reason
- **WHEN** the user says Not now to a slipping Meditation
- **THEN** another candidate can still be suggested

### Requirement: Result
After 14 days Insights SHALL compare the focus habit and all other habits together with the 28 days before the focus started. It SHALL show days a week for the habit and the completion rate of the others, whether they rose or fell. Until the user has opened it, the result SHALL take the place of the suggestion on the Insights page, as a card without numbers that opens the result page. The result page SHALL have one button that closes it; the next suggestion shows on the Insights page.

#### Scenario: Both rose
- **WHEN** Push-ups went from 4 to 6 days a week and the others from 58 % to 71 %
- **THEN** the result shows both changes

#### Scenario: No change
- **WHEN** neither moved
- **THEN** the result says so neutrally

#### Scenario: Too few days
- **WHEN** fewer than 8 of the 14 days were logged
- **THEN** no numbers are compared and the result says that there were too few days

### Requirement: Results don't claim a cause
The result SHALL say what changed while the habit was the focus, not that the focus changed it.

#### Scenario: Wording
- **WHEN** the other habits rose
- **THEN** the text places the rise in the same two weeks and names no cause

### Requirement: Past results
Insights SHALL keep the last 12 results on this device and let the user look at them.

#### Scenario: Third focus
- **WHEN** two focuses have ended
- **THEN** both results can be opened

### Requirement: Not released without sync
The focus and the nudge SHALL stay switched off in released versions until the user's decisions about them are shared between their devices.

#### Scenario: Released before sync
- **WHEN** a version is released while sync for the focus isn't built
- **THEN** it shows no focus, focus suggestion or nudge, and the rest of Insights works

### Requirement: Plus
The focus SHALL need Plus. Without it, Insights SHALL show the locked form of the section without hinting at what would be suggested. A running focus SHALL be kept when Plus ends and be visible again when it returns.

#### Scenario: Without Plus
- **WHEN** a user without Plus opens Insights
- **THEN** the focus section shows placeholders and names no habit
