# Spec Delta

## MODIFIED Requirements

### Requirement: One Insights page
The app SHALL have one Insights page that shows, in this order, the focus, going well, slipping, a weekday that stands out, what drives the user's days, up to 3 connections, the month so far, and the recaps. Every entry point SHALL lead to this page or to a page opened from it.

#### Scenario: Opening from the Calendar
- **WHEN** the user taps the Insights card on the Calendar page
- **THEN** the Insights page opens

#### Scenario: Going back
- **WHEN** the user opens a recap from the Home card and goes back
- **THEN** they return to Home

#### Scenario: New recap
- **WHEN** the latest recap wasn't opened yet
- **THEN** it comes first on the page until it was opened

### Requirement: Home card only for something new
The app SHALL show a card above the habits on Home only when there is an unseen recap, focus result, focus suggestion or connection, only while today is selected, and never more than one card at a time. They SHALL come in that order.

#### Scenario: Recap and connection both new
- **WHEN** a new month starts with an unseen recap and an unseen connection
- **THEN** only the recap card shows, and the connection card can show after the recap card is gone

#### Scenario: Nothing new
- **WHEN** everything has been seen
- **THEN** no card shows on Home

#### Scenario: Past day selected
- **WHEN** the user selects yesterday
- **THEN** the card is hidden until today is selected again

#### Scenario: Suggestions ignored
- **WHEN** two focus suggestions in a row ended without being opened
- **THEN** further suggestions show only in Insights until the user starts a focus

#### Scenario: Without Plus
- **WHEN** the user doesn't have Plus
- **THEN** the card never announces a focus or a result

### Requirement: Home card goes away
The Home card SHALL disappear for good for that recap, result, suggestion or connection when the user opens it, or 14 days after it first showed. A focus suggestion SHALL also disappear at the end of its week.

#### Scenario: Opened
- **WHEN** the user opens the recap card
- **THEN** the card is not shown again for that recap, also after a restart

#### Scenario: Ignored
- **WHEN** 14 days have passed since the card first showed
- **THEN** it is no longer shown

#### Scenario: New week
- **WHEN** a suggestion wasn't opened by Sunday
- **THEN** its card is gone on Monday

## ADDED Requirements

### Requirement: Locked Insights
Without Plus the page SHALL show the same sections as placeholders and one sheet with four points and one button. It SHALL name no habit's result and SHALL say that calendar, streaks and charts stay free.

#### Scenario: Nothing given away
- **WHEN** a user without Plus opens Insights while a habit is slipping
- **THEN** the placeholders look the same as when nothing slips
