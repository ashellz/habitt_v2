# Spec Delta

## Purpose

Defines which parts of Insights are free, which need Habitt Plus, and how the app shows locked parts honestly and without nagging.

## ADDED Requirements

### Requirement: Current stats stay free
Every statistic available before this change SHALL stay available without Plus and look the same.

#### Scenario: Free user
- **WHEN** a user without Plus opens the Calendar or a habit's details
- **THEN** streaks, completion ratio, strength over time and consistency work as before

### Requirement: Headlines are free
Without Plus, the app SHALL show for the latest recap the number of completed habits and the completion rate, and on Insights the number of connections found. All SHALL be the user's real numbers.

#### Scenario: Locked recap
- **WHEN** a user without Plus opens the November recap
- **THEN** they see completed habits and the completion rate, and a list of what Plus adds

#### Scenario: Locked quiet month
- **WHEN** the month has fewer than 10 logged days
- **THEN** only the number of completed habits shows, without a completion rate

#### Scenario: No connection found
- **WHEN** there are no connections
- **THEN** the locked page describes what connections are and does not say or hint that some were found

### Requirement: Everything else needs Plus
Habit of the month or year, most done, longest streak, what changed, connection details, past recaps, forecasts and bounce-back SHALL need Plus. Locked content SHALL NOT be shown blurred or with invented numbers.

#### Scenario: Locked connection
- **WHEN** a user without Plus views the Connections section of a habit with one connection
- **THEN** it says 1 connection was found without naming the other habit

### Requirement: Paywall only on a tap
The paywall SHALL open only when the user taps a locked part or its button.

#### Scenario: Opening Insights
- **WHEN** a user without Plus opens the Insights page
- **THEN** the page shows and no paywall opens by itself

#### Scenario: Buying Plus
- **WHEN** the user buys Plus from a locked page and the paywall closes
- **THEN** that page shows its full content without a restart

### Requirement: Locked Home card is limited
Without Plus, the Home card SHALL show only for a recap, at most once per calendar month. It SHALL NOT show on a day another ask was shown, or to users for whom support asks are hidden.

#### Scenario: Review prompt shown today
- **WHEN** the review prompt was requested today
- **THEN** the locked card does not show today

#### Scenario: New connection
- **WHEN** a connection is new for a user without Plus
- **THEN** no Home card shows for it

#### Scenario: Already donated
- **WHEN** the user marked "I already donated"
- **THEN** the locked Home card never shows

### Requirement: Losing Plus
When Plus ends, the app SHALL return to the locked states without deleting anything.

#### Scenario: Subscribing again
- **WHEN** a user's Plus ends and they subscribe again later
- **THEN** all recaps, also those of the months in between, are available

### Requirement: Hidden where Plus can't be bought
Where the store is not available and the user doesn't have Plus, the app SHALL show no Insights entry points.

#### Scenario: Web without Plus
- **WHEN** a user without Plus uses the web app
- **THEN** no Insights card or section shows
