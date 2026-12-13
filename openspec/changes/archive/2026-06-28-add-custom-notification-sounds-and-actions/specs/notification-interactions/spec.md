## ADDED Requirements

### Requirement: Tapping a habit notification opens that habit's details

When the user taps the body of a habit notification, the app SHALL navigate to that habit's details page using the `habit_id` carried in the notification payload. Navigation SHALL work without requiring an active widget context (via a global navigator key).

#### Scenario: Tap while app is running
- **WHEN** the app is in the foreground or background and the user taps a habit notification
- **THEN** the app navigates to the details page for the habit identified by the payload `habit_id`

#### Scenario: Tap launches a killed app (cold start)
- **WHEN** the app is terminated and the user taps a habit notification
- **THEN** the app launches and, once providers and storage are ready, navigates to that habit's details page

#### Scenario: Payload missing or habit not found
- **WHEN** a tapped notification has no `habit_id`, or the referenced habit no longer exists
- **THEN** the app opens normally to its default screen without error

### Requirement: Habit notifications expose a "Complete" action button

Each habit reminder notification SHALL include a "Complete" action button. Pressing it SHALL run in the background without requiring the app UI to be open, and SHALL not navigate the user into the app.

#### Scenario: Complete button is present
- **WHEN** a habit reminder notification is displayed
- **THEN** it shows a "Complete" action button alongside its content

#### Scenario: Pressing Complete does not force the app open
- **WHEN** the user presses "Complete" on a notification
- **THEN** the action is handled in the background and the user is not navigated into a foreground screen

### Requirement: Complete action records a deferred completion

Pressing "Complete" SHALL record a pending completion (habit id + target date) to local persistent storage from the background isolate. The reminder for that habit on that day SHALL be dismissed/cancelled. The pending record SHALL survive until the app next processes it.

#### Scenario: Pending completion persisted
- **WHEN** the user presses "Complete" for habit H on day D
- **THEN** a pending completion {H, D} is written to local storage and the corresponding reminder for H on D is cancelled

#### Scenario: Multiple completions queue up
- **WHEN** the user presses "Complete" on several habit notifications while the app is closed
- **THEN** all of them are recorded as distinct pending completions

#### Scenario: Duplicate press is idempotent
- **WHEN** the user presses "Complete" twice for the same habit and day
- **THEN** at most one pending completion for {H, D} is queued

### Requirement: Pending completions are drained through real completion logic on resume

On app start and on resume to the foreground, the app SHALL drain the pending-completion queue by applying each entry through the app's normal habit-completion path (the same logic that updates progress, streaks, and stats), then remove drained entries from the queue.

#### Scenario: Queue drained on resume
- **WHEN** the app comes to the foreground with pending completions queued
- **THEN** each pending habit is completed for its recorded date via the standard completion logic, and the queue is cleared

#### Scenario: Streaks and stats stay correct
- **WHEN** a pending completion is drained
- **THEN** the habit's progress, streak, and statistics reflect the completion exactly as if it had been completed in-app on that date

#### Scenario: Already-completed habit is skipped
- **WHEN** a pending completion targets a habit/day that is already marked complete
- **THEN** draining that entry makes no further change and the entry is removed from the queue
