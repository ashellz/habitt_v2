## MODIFIED Requirements

### Requirement: Tapping a habit notification opens that habit's details

When the user taps the body of a habit notification, the app SHALL resolve navigation to a fixed target stack of `MainPage -> HabitDetails(habitId)` for the habit identified by the payload `habit_id`, reconciling against whatever is currently displayed rather than unconditionally pushing a new page. Navigation SHALL work without requiring an active widget context (via a global navigator key).

Resolution SHALL follow this order:
1. If any screen with unsaved changes (habit edit sheet, profile edit sheet, or notification settings) is currently displayed, the tap SHALL be ignored entirely — no navigation occurs and no state is retained for later.
2. Otherwise, if the currently displayed screen is already the habit details page for the tapped `habit_id`, no navigation occurs.
3. Otherwise, if the currently displayed screen is the habit details page for a different habit, that page SHALL be replaced (popped, then the tapped habit's details pushed) rather than stacked on top of.
4. Otherwise, the app SHALL pop back to the main page and then push the tapped habit's details.

#### Scenario: Tap while app is running with no relevant screen open
- **WHEN** the app is in the foreground or background and the user taps a habit notification, and no habit details page or unsaved-changes screen is currently displayed
- **THEN** the app navigates from the main page to the details page for the habit identified by the payload `habit_id`

#### Scenario: Tap while that habit's details page is already open
- **WHEN** the user taps a notification for habit `N` while the details page for habit `N` is already the currently displayed screen
- **THEN** the app performs no navigation

#### Scenario: Tap while a different habit's details page is open
- **WHEN** the user taps a notification for habit `N` while the details page for a different habit is the currently displayed screen
- **THEN** the app closes the other habit's details page and opens the details page for habit `N`, without stacking both pages

#### Scenario: Tap while an unrelated screen is open
- **WHEN** the user taps a notification for habit `N` while a screen with no unsaved changes (e.g. settings) is the currently displayed screen
- **THEN** the app returns to the main page and then opens the details page for habit `N`

#### Scenario: Tap while a screen has unsaved changes
- **WHEN** the user taps a habit notification while the habit edit sheet, the profile edit sheet, or the notification settings page currently has unsaved changes
- **THEN** the app performs no navigation and does not discard the unsaved changes, and does not apply the navigation later once the screen closes

#### Scenario: Tap launches a killed app (cold start)
- **WHEN** the app is terminated and the user taps a habit notification
- **THEN** the app launches and, once providers and storage are ready, navigates to that habit's details page

#### Scenario: Payload missing or habit not found
- **WHEN** a tapped notification has no `habit_id`, or the referenced habit no longer exists
- **THEN** the app opens normally to its default screen without error
