## ADDED Requirements

### Requirement: Absence detection

The system SHALL treat a user as returning from absence when the number of whole days between the persisted `lastOpenedDate` and the current date is greater than or equal to a configurable threshold, whose default value SHALL be 7 days.

#### Scenario: Gap meets the threshold

- **WHEN** the app launches and `lastOpenedDate` is 7 or more days before today
- **THEN** the welcome-back page is presented before the user can interact with the home page

#### Scenario: Gap below the threshold

- **WHEN** the app launches and `lastOpenedDate` is fewer than 7 days before today
- **THEN** no welcome-back page is presented and the normal day-rollover behaviour proceeds unchanged

#### Scenario: First ever launch

- **WHEN** the app launches and no `lastOpenedDate` has ever been persisted
- **THEN** no welcome-back page is presented

### Requirement: Suppression after backup restore

Restoring a backup can set `lastOpenedDate` to a value months in the past on a device that is effectively new. The system SHALL NOT present the welcome-back page for a gap that was produced by a restore rather than by genuine user absence.

#### Scenario: Gap created by restoring a backup

- **WHEN** a user restores a backup whose `lastOpenedDate` is 400 days in the past
- **THEN** the welcome-back page is not presented
- **AND** the absence is treated as explained, so it does not trigger the page on any subsequent launch either

#### Scenario: Genuine absence on a device that has previously restored

- **WHEN** a user restored a backup at some earlier point, then used the app normally, then stayed away for 12 days
- **THEN** the welcome-back page is presented for the 12-day gap

### Requirement: Single presentation per absence

The system SHALL present the welcome-back page at most once for any given absence. The marker recording that an absence has been surfaced SHALL be written when the page is first presented, not when it is dismissed, so that an interrupted launch cannot cause the full experience to replay.

#### Scenario: User dismisses the page

- **WHEN** the user presses either "Start again" or "Let's go"
- **THEN** the page is not presented again for that absence on any later launch

#### Scenario: App is killed during the intro animation

- **WHEN** the app is terminated while the welcome-back page is animating in, and is relaunched during the same absence
- **THEN** the welcome-back page is presented again in its resting state without replaying the intro animation
- **AND** the exit animation still plays when the user presses "Start again" or "Let's go"

#### Scenario: A new absence occurs later

- **WHEN** a user who already saw the page for a previous absence stays away for another 9 days
- **THEN** the welcome-back page is presented again, with the intro animation, for the new absence

### Requirement: No active habits

The welcome-back page exists to help a user resume their habits. When there are none to resume it SHALL be skipped.

#### Scenario: All habits are paused or deleted

- **WHEN** a qualifying absence is detected and the user has no habits with `isDeleted != true` and `isPaused != true`
- **THEN** the welcome-back page is not presented
- **AND** the absence is marked as surfaced so it does not trigger on a later launch

### Requirement: Statistics are captured before the reset

The day-rollover path resets current streaks, and the materialization of absent days breaks them. The welcome-back page SHALL display values that reflect the user's record as it stood before the absence was accounted for, either by capturing them prior to the reset or by reading values that survive the reset by construction.

#### Scenario: Displayed record is not zeroed by the rollover

- **WHEN** the welcome-back page is presented after a 23-day absence during which the user's current streaks were reset to zero
- **THEN** the page displays the user's longest perfect-days streak and longest habit streaks as non-zero values reflecting their pre-absence record

#### Scenario: The streak has already broken before the page reads it

- **WHEN** the absent days have been materialized and the current streak has consequently fallen to zero
- **THEN** the page still displays the pre-absence longest streaks rather than zeroes

### Requirement: Page content

The welcome-back page SHALL acknowledge the length of the absence and SHALL otherwise present the user's preserved record. It SHALL NOT offer the user any option to preserve, restore, or relabel their reset streaks, and it SHALL NOT enumerate every habit together with its reset value. It SHALL NOT claim that habit strength was preserved, since habit strength is recency-weighted and a returning user has no recent evidence.

#### Scenario: Page presents absence and preserved record

- **WHEN** the welcome-back page is displayed
- **THEN** it states how long the user was away
- **AND** it displays the longest perfect-days streak and the longest streaks of a small number of featured habits
- **AND** it offers no control that would alter the reset streak values
- **AND** it makes no claim about habit strength being preserved

### Requirement: Featured habits

The habits featured in the preserved-record section SHALL be those the user was performing best at when the absence began, so that the record shown is both impressive and recent rather than a stale personal best from long ago.

#### Scenario: Habits at their peak are featured

- **WHEN** the user has one habit whose longest streak was set shortly before the absence and another whose longest streak was set a year earlier
- **THEN** the habit whose record was set shortly before the absence is featured in preference to the older one

#### Scenario: Record data is unavailable

- **WHEN** no habit has a recorded longest streak
- **THEN** the preserved-record section is omitted rather than displaying zeroes

### Requirement: Absence duration formatting

The stated length of an absence SHALL be expressed in units appropriate to its magnitude rather than as a raw day count for all durations.

#### Scenario: Absence under one month

- **WHEN** the absence is 23 days
- **THEN** the page expresses the duration in days

#### Scenario: Absence of several months

- **WHEN** the absence is 100 days
- **THEN** the page expresses the duration in months

#### Scenario: Absence over a year

- **WHEN** the absence is 428 days
- **THEN** the page expresses the duration as a combination of years and months, for example "1 year and 2 months"

### Requirement: Presentation and animation

The welcome-back page SHALL be presented over the already-built home page so that dismissing it reveals the home page rather than constructing it. The intro animation SHALL NOT be dismissible by tapping.

#### Scenario: Page covers the home page

- **WHEN** the welcome-back page is presented
- **THEN** the home page is not visible to the user at any point before the page's background covers the screen

#### Scenario: Tapping during the intro

- **WHEN** the user taps the screen while the intro animation is playing
- **THEN** the animation continues to completion and is not skipped

#### Scenario: Dismissal reveals the home page

- **WHEN** the user presses "Start again" or "Let's go"
- **THEN** the page's background re-covers the screen, the page is dismissed, and the home page is revealed already built underneath

#### Scenario: Reduced motion is enabled

- **WHEN** the platform reports that animations should be disabled
- **THEN** the page is presented and dismissed without the grain and gradient animation, while remaining fully functional

### Requirement: Primary action

The welcome-back page SHALL offer a primary action that returns the user to the app with every habit resuming exactly as it was before the absence.

#### Scenario: User chooses to start again

- **WHEN** the user presses "Start again"
- **THEN** no habit's paused state is altered
- **AND** the user is returned to the home page
