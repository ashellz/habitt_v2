## ADDED Requirements

### Requirement: Overview widgets open the home page
Tapping the Streak, Streak week, or Today ring home screen widget SHALL always open Habitt to the main home page, never directly into a habit's Log progress dialog or details page.

#### Scenario: Tap Today ring with unfinished habits
- **WHEN** the user taps the Today ring widget while one or more habits (including amount or duration habits) are unfinished
- **THEN** Habitt opens to the main home tab (popping any open inner route unless blocked by unsaved changes) and does not open a Log progress dialog

#### Scenario: Tap Today ring when perfect or empty
- **WHEN** the user taps the Today ring widget when today is complete, has nothing scheduled, or the app has no habits
- **THEN** Habitt opens to the main home tab

#### Scenario: Tap Streak or Streak week widget
- **WHEN** the user taps the Streak or Streak week widget
- **THEN** Habitt opens to the main home tab

### Requirement: Tapping a habit row in Up next always opens habit details
Tapping the habit row body on an interactive row, or anywhere on a read-only row (or any row on iOS 15–16), in the Up next widget SHALL open that habit's details page for today — regardless of whether the habit is a checkbox, amount, duration, time-of-day, or Health-linked habit, and regardless of its completion state.

#### Scenario: Tap an unfinished amount or duration habit row in Up next
- **WHEN** the user taps the emoji/name/progress area of an unfinished amount or duration habit row in Up next
- **THEN** Habitt sets the selected date to today and opens that habit's details page instead of the Log progress dialog

#### Scenario: Tap a checkbox, Health-linked, time-of-day, or completed habit row in Up next
- **WHEN** the user taps the row body (or anywhere on a read-only row) in Up next
- **THEN** Habitt opens that habit's details page for today

#### Scenario: Cold start and warm start navigation
- **WHEN** a habit row in Up next launches Habitt from a terminated state or wakes it from the background (including when another habit's details page is currently open)
- **THEN** Habitt reconciles the navigation stack and displays that habit's details page without stacking duplicate details pages

#### Scenario: Tap non-row areas of Up next
- **WHEN** the user taps the Streak tile, header/padding, "Day complete", "Nothing scheduled today", or "No habits" area of Up next
- **THEN** Habitt opens to the main home tab

### Requirement: Legacy widget log URI remains compatible
The app's `WidgetLaunchHandler` SHALL continue to parse legacy `habitt://widget/log?habit=<id>` URIs alongside `habitt://widget/details?habit=<id>` and `habitt://widget/home` so stale widget intents created before an app update still open the habit cleanly.

#### Scenario: Legacy log URI received after upgrade
- **WHEN** `WidgetLaunchHandler` receives `habitt://widget/log?habit=<id>`
- **THEN** it continues to route the habit without throwing or ignoring the tap
