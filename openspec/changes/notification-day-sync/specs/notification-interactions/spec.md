## MODIFIED Requirements

### Requirement: Tapping a habit notification opens that habit's details

When the user taps the body of a habit notification, the app SHALL set `HabitProvider.selectedDate` to the notification's day (from the payload's `habit_day`) and then navigate to that habit's details page using the `habit_id` carried in the notification payload. The `selectedDate` update SHALL be applied unconditionally, even when navigation itself resolves to a no-op because that habit's details page is already the top of the stack. Navigation SHALL work without requiring an active widget context (via a global navigator key).

#### Scenario: Tap while app is running
- **WHEN** the app is in the foreground or background and the user taps a habit notification
- **THEN** the app navigates to the details page for the habit identified by the payload `habit_id`

#### Scenario: Tap launches a killed app (cold start)
- **WHEN** the app is terminated and the user taps a habit notification
- **THEN** the app launches and, once providers and storage are ready, navigates to that habit's details page

#### Scenario: Payload missing or habit not found
- **WHEN** a tapped notification has no `habit_id`, or the referenced habit no longer exists
- **THEN** the app opens normally to its default screen without error

#### Scenario: Today's notification overrides a stale past-day selection
- **WHEN** `selectedDate` is set to a past day and the user taps a notification for today
- **THEN** `selectedDate` becomes today before the details page is shown, and the page and its primary action button act on today

#### Scenario: Past-day notification sets the selected day
- **WHEN** the user taps a notification whose payload day is a past date
- **THEN** `selectedDate` becomes that past date before the details page is shown, and the page and its primary action button act on that date

#### Scenario: Details page already open for a different day
- **WHEN** the habit's details page is already the top of the navigation stack (so no push/replace occurs) and the user taps a notification for that same habit on a different day than the current `selectedDate`
- **THEN** `selectedDate` still updates to the tapped notification's day even though navigation itself is a no-op

## ADDED Requirements

### Requirement: Completing a habit dismisses its tray notification for that day

When a habit transitions from not-completed to completed for a given day — through any completion path (mark-complete, amount logging, or duration logging), for any schedule type, whether the day is today or a past day — the app SHALL cancel/dismiss that habit's notification(s) for that specific day from the notification tray.

#### Scenario: Daily habit completed today
- **WHEN** a daily habit with a pending or delivered notification for today is marked complete for today
- **THEN** today's notification for that habit is cancelled and, if already delivered, dismissed from the tray

#### Scenario: Any schedule type completed for a past day
- **WHEN** a habit (daily, weekly, monthly, or custom) is completed for a past day that has a delivered notification still in the tray
- **THEN** that past day's notification for the habit is dismissed from the tray

#### Scenario: Weekly or monthly habit completed today
- **WHEN** a weekly or monthly habit is completed today
- **THEN** today's notification for that habit is cancelled/dismissed in addition to any future rescheduling triggered by the completion

#### Scenario: No notification existed for that day
- **WHEN** a habit is completed for a day that never had a notification scheduled
- **THEN** the dismissal step has no effect and does not raise an error

#### Scenario: Skipping a habit does not dismiss notifications
- **WHEN** a habit is skipped (not completed) for a day
- **THEN** no notification dismissal occurs as a result of the skip
