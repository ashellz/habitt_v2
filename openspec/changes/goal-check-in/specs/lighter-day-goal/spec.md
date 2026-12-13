## ADDED Requirements

### Requirement: A habit can have a goal for today only

A habit that tracks an amount or a duration SHALL be able to hold a goal for the current day only, in the same unit as its usual goal. When it is set, completion for that day SHALL be judged against it, and the usual goal SHALL stay unchanged. It SHALL be cleared when the day rolls over. It SHALL be kept in that day's snapshot so history knows the day was lighter.

#### Scenario: Lowering today's goal completes the habit

- **WHEN** a 30 min habit has 18 min logged and the user sets today's goal to 18 min
- **THEN** the habit SHALL be completed for today and its usual goal SHALL still be 30 min

#### Scenario: Goal above current progress

- **WHEN** a 30 min habit has 18 min logged and the user sets today's goal to 22 min
- **THEN** the habit SHALL stay not completed and SHALL complete once 22 min is logged

#### Scenario: Next day

- **WHEN** the day rolls over after a lighter day
- **THEN** the new day SHALL use the usual goal and the previous day's snapshot SHALL still show the lighter goal

### Requirement: Everything showing today's progress uses today's goal

Every place that shows today's progress or completion against the goal SHALL use today's goal when one is set. This includes completion updates, the habit card, the log progress dialog, notification progress text and the home screen widget snapshot. Stats totals and the goal check-in analysis SHALL use the real logged values and the usual goal.

#### Scenario: Habit card after lowering

- **WHEN** today's goal of a 30 min habit is set to 22 min with 18 min logged
- **THEN** the habit card SHALL show 18 / 22 min

### Requirement: Lighter day is synced as day-state

Today's goal SHALL be backed up and synced as day-state together with that day's progress. It SHALL resolve by the same rule as the day's progress. Data without the field SHALL read as no lighter day.

#### Scenario: Restoring an older backup

- **WHEN** a backup made before this change is restored
- **THEN** every habit and day SHALL read as having no lighter day

### Requirement: Eligibility for the lighter-day offer

The lighter-day offer SHALL apply only to a habit that meets all of these:
- it is required (not optional);
- it tracks an amount or a duration;
- it is scheduled today;
- it is not completed, skipped or paused;
- its usual goal is at least two rounding steps;
- it has lighter days left this week (except for a habit whose streak ends tonight, see below).

At least one of these reasons SHALL also hold (a habit whose streak ends tonight always qualifies):
- its previous scheduled day was missed or partial;
- its streak has recent misses;
- its goal was met on fewer than half of its recent qualifying days (with at least 4 such days).

#### Scenario: Missed yesterday

- **WHEN** a required 25 min habit was missed yesterday and has 0 min today in the evening
- **THEN** the habit SHALL be eligible

#### Scenario: Doing well

- **WHEN** a habit was completed on its previous scheduled day, has no recent misses, and meets its goal on most days
- **THEN** the habit SHALL NOT be eligible

#### Scenario: Allowance used up

- **WHEN** the habit already had 2 lighter days this week
- **THEN** the habit SHALL NOT be eligible

### Requirement: Offered values

With progress `p` > 0, the offer SHALL include:
- `p` itself, which completes today at once;
- up to two values between `p` and the usual goal, at one third and two thirds of the way.

With no progress, the offer SHALL include 25%, 40% and 60% of the usual goal. All values except `p` SHALL be rounded down to the clean step that applies to the usual goal, with a minimum of one step. Values that are duplicates, not above the progress (except `p` itself), or not below the usual goal SHALL be dropped. At most 3 values SHALL be offered.

#### Scenario: Partial progress

- **WHEN** a 30 min habit has 18 min logged
- **THEN** the offer SHALL be 18 min (done), 20 min and 25 min

#### Scenario: No progress

- **WHEN** a 25 min habit has nothing logged
- **THEN** the offer SHALL be 5, 10 and 15 min

### Requirement: A streak that ends tonight always gets an offer

A habit is at risk tonight when it has a running streak, its consecutive misses equal the miss tolerance, and it has no progress today. When the perfect-days streak is critical, every required habit with no progress today is also at risk. An at-risk habit SHALL get the evening offer even if none of the other eligibility reasons apply, and SHALL take priority over every other habit. Its copy SHALL say the streak ends tonight and give its length.

When lighter days are left, the offer SHALL be the normal lighter-day offer. When none are left, the offer SHALL instead ask the user to log any amount, opening the log progress dialog. That keeps the streak alive as a partial day without using the allowance and without lowering any goal.

#### Scenario: Two misses in a row, allowance left

- **WHEN** a 25 min habit with a 12-day streak was missed on the last two scheduled days and has nothing logged today
- **THEN** the evening offer SHALL be for this habit first, say the 12-day streak ends tonight, and offer 5, 10 and 15 min

#### Scenario: Two misses in a row, allowance used up

- **WHEN** the same habit already had 2 lighter days this week
- **THEN** the offer SHALL ask the user to log any amount to keep the streak, SHALL open the log progress dialog, and SHALL NOT set a lighter goal

#### Scenario: Lighter goal saves and grows the streak

- **WHEN** the user picks 10 min from the at-risk offer and logs 10 min
- **THEN** the habit SHALL be completed, its streak SHALL become 13 and its miss count SHALL reset

#### Scenario: Perfect-days streak at risk

- **WHEN** the perfect-days streak is critical and Reading has no progress today while every other habit is done
- **THEN** Reading SHALL get the at-risk offer

### Requirement: Weekly allowance

A habit SHALL have at most 2 lighter days per Monday-to-Sunday week, counted from that week's days. The offer SHALL show how many lighter days are left this week.

#### Scenario: One left

- **WHEN** the habit had one lighter day on Tuesday and it is Thursday evening
- **THEN** the offer SHALL say 1 lighter day is left this week

### Requirement: Evening notification

When goal check-in notifications are on, the app SHALL schedule at most one goal check-in notification per evening, at 20:25 local time, for the highest-priority eligible habit. Priority order: a habit whose streak ends tonight first, then missed yesterday, then the closest to its goal, then app order. The notification SHALL be re-evaluated whenever progress changes, the app opens or resumes, or the day rolls over. It SHALL be cancelled when no habit is eligible any more. It SHALL offer:
- "Count it" when there is progress;
- "Choose a smaller goal", which opens the lighter-day sheet;
- a way to keep the usual goal.

It SHALL NOT be scheduled when notifications are off.

#### Scenario: Completed before the evening

- **WHEN** the eligible habit is completed at 19:00
- **THEN** that evening's goal check-in notification SHALL be cancelled or moved to another eligible habit

#### Scenario: Count it from the notification

- **WHEN** the user taps "Count it" on "Reading: 18 of 30 min"
- **THEN** today's goal for Reading SHALL become 18 min and Reading SHALL be completed for today

### Requirement: In-app lighter-day sheet

When the app is opened or resumed at or after the evening time with an eligible habit, and no other sheet is open, the app SHALL show the lighter-day sheet for the highest-priority eligible habit, at most once per habit per day. The sheet SHALL show:
- the habit's icon;
- a title and description;
- the usual goal next to the chosen goal for today;
- the offered values as a single-choice selector;
- an action that keeps the usual goal and one that sets the chosen goal;
- how many lighter days are left this week.

When the weekly check-in sheet is also due, the lighter-day sheet SHALL go first.

#### Scenario: Opening the app in the evening

- **WHEN** the user opens the app at 21:00 and Reading is eligible with 18 of 30 min
- **THEN** the lighter-day sheet for Reading SHALL show with 18 min (done), 20 min and 25 min

#### Scenario: Already shown today

- **WHEN** the user dismissed Reading's lighter-day sheet earlier this evening and opens the app again
- **THEN** the sheet SHALL NOT show again for Reading today

### Requirement: Lighter days look different

A day completed with a lighter goal SHALL be shown differently from a day completed with the usual goal:
- the habit's check SHALL be dashed;
- the habit's row SHALL mention the usual goal;
- the day's arc on the home week strip SHALL be dashed when all habits are done and at least one was lighter.

Lighter days SHALL count as completed for streaks and completion rate.

#### Scenario: Day list

- **WHEN** Reading was completed on Tuesday with a lighter goal of 18 min against 30 min
- **THEN** Tuesday's list SHALL show Reading with a dashed check, 18 / 18 min and "Usual goal 30 min"

#### Scenario: Streak

- **WHEN** a habit with a 12-day streak is completed today with a lighter goal
- **THEN** its streak SHALL become 13
