## ADDED Requirements

### Requirement: One-time indicator on yesterday's pill
The main-page day strip SHALL display a small circular indicator dot on yesterday's day-pill when the discovery-hint preference is not yet marked discovered AND yesterday's date is not before `dateJoined`. The dot SHALL NOT be shown on any other pill, and SHALL NOT be shown at all once the preference is marked discovered.

#### Scenario: Dot shown on first launch after update
- **WHEN** the user opens the app and has never selected a non-today date, and yesterday is on or after `dateJoined`
- **THEN** yesterday's pill on the day strip shows the indicator dot

#### Scenario: No valid previous day yet
- **WHEN** the user's `dateJoined` is today (yesterday is before `dateJoined`)
- **THEN** no indicator dot is shown anywhere on the strip

#### Scenario: Hint already dismissed
- **WHEN** the discovery-hint preference is already marked discovered
- **THEN** no indicator dot is shown, regardless of which day is "yesterday"

### Requirement: Permanent dismissal on first non-today selection
The discovery-hint preference SHALL be persisted via `PreferencesProvider` and SHALL be marked discovered the first time the user selects any date other than today, through either the day strip or the expanded month calendar. Once marked discovered, the preference SHALL remain discovered permanently (it SHALL NOT be reset by any user action).

#### Scenario: Selecting a past day via the strip dismisses the hint
- **WHEN** the user taps a previous day's pill on the day strip while the hint is showing
- **THEN** the discovery-hint preference is persisted as discovered and the dot no longer appears on any future app launch

#### Scenario: Selecting a past day via the month calendar also dismisses the hint
- **WHEN** the user selects a previous day from the expanded month calendar (not the day strip) while the hint is showing
- **THEN** the discovery-hint preference is persisted as discovered and the dot no longer appears on any future app launch

#### Scenario: Selecting today does not dismiss the hint
- **WHEN** the user selects today's date (already the default selection)
- **THEN** the discovery-hint preference is unchanged

### Requirement: All users are eligible
The discovery-hint preference SHALL default to not-discovered for every install, regardless of account age, with no migration or exemption applied to existing users.

#### Scenario: Existing long-time user updates the app
- **WHEN** a user who joined the app long ago updates to a version including this change and has never previously selected a non-today date
- **THEN** the indicator dot appears on their next visit to the main page under the same conditions as a new user

### Requirement: Yesterday remains visible when the hint is active
When the discovery-hint conditions are met and yesterday's pill would not otherwise fall within the day strip's default at-rest viewport, the strip SHALL adjust its initial scroll position by exactly one day-increment so that yesterday's pill (and its indicator dot) is visible without requiring the user to scroll.

#### Scenario: Hint active on a day where yesterday is off-screen at rest
- **WHEN** the strip's default future-fill padding would leave yesterday's pill outside the visible range at rest, and the discovery-hint conditions are met
- **THEN** the strip opens scrolled one day-increment left of its usual rest position so yesterday's pill is visible

#### Scenario: Hint inactive or yesterday already visible
- **WHEN** the discovery-hint conditions are not met, or yesterday's pill already falls within the default at-rest viewport
- **THEN** the strip opens at its normal rest position with no adjustment
