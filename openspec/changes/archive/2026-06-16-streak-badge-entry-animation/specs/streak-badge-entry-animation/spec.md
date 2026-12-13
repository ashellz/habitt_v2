## ADDED Requirements

### Requirement: Streak badges animate in on cold start
After the app is launched from a terminated state and habits finish loading, each visible `StreakBadge` SHALL animate in with a fade (opacity 0→1) and upward float (vertical offset 0.3→0) in sorted habit order.

#### Scenario: Cold start with habits that have streaks
- **WHEN** the app is opened from a terminated state and habits are loaded and today is the active date
- **THEN** each `StreakBadge` fades and floats in, with each subsequent habit in the sorted list delayed by 100ms relative to the previous

#### Scenario: Cold start with no streak badges visible
- **WHEN** the app is opened and no habits have active streaks (or `showStreakBadge` preference is off)
- **THEN** no entrance animation plays

### Requirement: Streak badges animate in when returning to today
When the user selects today in the week progress bar after having selected a past date, each visible `StreakBadge` SHALL replay the staggered entrance animation.

#### Scenario: User navigates from past date back to today
- **WHEN** the user taps today's date in the week progress bar after previously viewing a past date
- **THEN** streak badges fade and float in with 100ms staggered delay per habit index

#### Scenario: User taps today when already on today
- **WHEN** the user taps today's date while today is already selected
- **THEN** the entrance animation does NOT replay (the trigger only fires on an actual transition into today, not on re-selecting the current day)

### Requirement: Animation does not play on routine widget rebuilds
The entrance animation SHALL NOT trigger on Provider updates, hot reload, or background/foreground cycles that do not correspond to the two defined trigger events.

#### Scenario: Habit is completed while on today
- **WHEN** the user marks a habit as completed
- **THEN** the existing completion gradient animation plays; the streak badge entrance animation does NOT replay

#### Scenario: App is backgrounded and foregrounded
- **WHEN** the app is sent to the background and brought back
- **THEN** no streak badge entrance animation plays

### Requirement: Streak badges fade out simultaneously when leaving today

When the user selects any non-today date after having been on today, all visible `StreakBadge` widgets SHALL fade out simultaneously over 300ms before being removed from the tree.

#### Scenario: User navigates from today to a past date

- **WHEN** the user taps a non-today date in the week progress bar while today is the active date
- **THEN** all streak badges fade from fully visible to invisible simultaneously over 300ms, then are removed from the widget tree

#### Scenario: No stagger on exit

- **WHEN** the exit animation plays
- **THEN** all badges begin fading at the same time — there is no per-habit delay

#### Scenario: Exit is fade only (no slide)

- **WHEN** the exit animation plays
- **THEN** badges fade in opacity only; no vertical movement occurs

#### Scenario: Non-today to non-today navigation

- **WHEN** the user taps a non-today date while already on a non-today date
- **THEN** no fade-out animation plays (no streak badges were visible)

#### Scenario: Entry cancels in-progress exit

- **WHEN** the user navigates today → non-today → today before the exit animation completes
- **THEN** the exit animation stops immediately and the entry animation plays from the beginning

### Requirement: Stagger order follows sorted habit list
The per-habit delay SHALL be computed from the habit's index in `HabitProvider.todaysHabits`, which is sorted by `categoryId ASC`, then `order ASC`, then `id ASC`.

#### Scenario: Habit at index 0
- **WHEN** the entrance animation is triggered
- **THEN** the first habit's badge animates immediately (0ms delay)

#### Scenario: Habit at index N
- **WHEN** the entrance animation is triggered
- **THEN** the habit's badge starts animating after `N × 100ms`

#### Scenario: Habit not present in todaysHabits (past-day view)
- **WHEN** the selected date is not today and the badge is not rendered
- **THEN** no animation plays (the `if (isToday)` guard prevents rendering)
