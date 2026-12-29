# Spec Delta

## Purpose

Helps the user come back right after a first miss, for the habits where a second miss usually means a longer break.

## ADDED Requirements

### Requirement: When it is offered
Insights SHALL offer the nudge for a habit that had at least 5 misses in the last 180 days, of which at least 40 % lasted 3 or more planned days. It SHALL be off until the user turns it on for that habit.

#### Scenario: Long breaks
- **WHEN** 3 of 6 misses of Meditation lasted 3 or more planned days
- **THEN** Insights says so and offers the nudge

#### Scenario: Comes back quickly
- **WHEN** nearly every miss ends the next planned day
- **THEN** no nudge is offered

### Requirement: Only after a first miss
The nudge SHALL come on the next planned day after a single missed one, once per miss, and not when that day is already completed or the habit is paused. Missed and next days SHALL follow the habit's schedule: days it isn't planned on are neither missed nor nudged.

#### Scenario: Missed yesterday
- **WHEN** a daily habit was done on Monday and missed on Tuesday
- **THEN** the nudge comes on Wednesday

#### Scenario: Weekend between
- **WHEN** a Monday to Friday habit was done on Thursday and missed on Friday
- **THEN** the nudge comes on Monday, not on Saturday or Sunday

#### Scenario: Second miss
- **WHEN** Tuesday and Wednesday were both missed
- **THEN** there is no nudge on Thursday

#### Scenario: App not opened
- **WHEN** the user doesn't open the app after the miss
- **THEN** the nudge still comes

#### Scenario: Logged later
- **WHEN** the user marks Tuesday as done on Wednesday morning before the nudge
- **THEN** the nudge doesn't come

### Requirement: Wording
The nudge SHALL say that the habit was missed yesterday only when the missed planned day was the day before. Otherwise it SHALL say that it was missed last time.

#### Scenario: Missed yesterday
- **WHEN** a daily habit was missed on Tuesday
- **THEN** Wednesday's nudge says "You missed it yesterday"

#### Scenario: Missed last time
- **WHEN** a Monday to Friday habit was missed on Friday
- **THEN** Monday's nudge says "You missed it last time"

### Requirement: No extra notification for habits with reminders
For a habit with a reminder that day, the first reminder SHALL carry the nudge's text at its usual time. The nudge SHALL never move a reminder. Alarms SHALL stay unchanged.

#### Scenario: Reminder at 08:00
- **WHEN** Meditation has a reminder at 08:00
- **THEN** on the day after the miss one notification comes at 08:00, with the nudge's text

### Requirement: Habits without a reminder
For habits without a reminder on that day the nudge SHALL come at a time that fits the habit's time of day: 12:00 for morning, 16:00 for afternoon, 18:00 for evening and any time. It SHALL come for at most one habit a day, and not for a habit that gets the evening goal check-in that day.

#### Scenario: Two habits missed
- **WHEN** two habits without reminders were missed yesterday
- **THEN** one notification comes, for the first of them in the app's order

#### Scenario: Morning habit
- **WHEN** a morning habit without a reminder was missed
- **THEN** its nudge comes at 12:00

### Requirement: Turning it off
The user SHALL be able to turn the nudge off for the habit in Insights and for all habits in the notification settings. It SHALL also stop when notifications are off or Plus ends.

#### Scenario: Plus ends
- **WHEN** Plus is no longer active
- **THEN** reminders have their usual text again and no separate nudge comes
