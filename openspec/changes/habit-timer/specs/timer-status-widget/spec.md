## ADDED Requirements

### Requirement: Main-page timer status widget

While a timer session is running or paused, the main page SHALL show a timer
status widget above the habit list. The widget SHALL display the active habit's
elapsed and target time and a running/paused indicator. Tapping it SHALL open
the `TimerDialog` for the active habit. When the timer is stopped, the widget
SHALL be hidden; when paused, it SHALL remain visible and indicate the paused
state.

#### Scenario: Widget appears while running

- **WHEN** a timer is running
- **THEN** the timer status widget is shown above the habit list with live elapsed and target time

#### Scenario: Tapping opens the dialog

- **WHEN** the user taps the timer status widget
- **THEN** the `TimerDialog` for the active habit opens

#### Scenario: Paused keeps the widget, stopped hides it

- **WHEN** the timer is paused
- **THEN** the widget remains visible and indicates the paused state

#### Scenario: Stopping hides the widget

- **WHEN** the timer is stopped
- **THEN** the timer status widget is hidden

#### Scenario: Widget shows regardless of habit filtering

- **WHEN** a timer is active and its habit is filtered out of the current main-page view (category/time filter)
- **THEN** the timer status widget is still shown on the main page
- **AND** its visibility is not gated by the visible habit list
