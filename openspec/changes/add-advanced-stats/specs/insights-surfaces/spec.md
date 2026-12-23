# Spec Delta

## Purpose

Gives recaps, connections and later insights one page, and lets people find it from Home, the Calendar and a habit's details without getting in the way of tracking.

## ADDED Requirements

### Requirement: One Insights page
The app SHALL have one Insights page that shows, in this order, the latest recap, connections and past recaps. Every entry point SHALL lead to this page or to a page opened from it.

#### Scenario: Opening from the Calendar
- **WHEN** the user taps the Insights card on the Calendar page
- **THEN** the Insights page opens

#### Scenario: Going back
- **WHEN** the user opens a recap from the Home card and goes back
- **THEN** they return to Home

### Requirement: Past recaps list
The Insights page SHALL list past recaps, newest first, with years and months. A month without logged days between used months SHALL be listed as "Nothing logged" and SHALL NOT open.

#### Scenario: Unused month in between
- **WHEN** July and September have logged days and August has none
- **THEN** August is listed as nothing logged and tapping it does nothing

### Requirement: Home card only for something new
The app SHALL show a card above the habits on Home only when there is an unseen recap or an unseen connection, only while today is selected, and never more than one card at a time. A recap SHALL come before a connection.

#### Scenario: Recap and connection both new
- **WHEN** a new month starts with an unseen recap and an unseen connection
- **THEN** only the recap card shows, and the connection card can show after the recap card is gone

#### Scenario: Nothing new
- **WHEN** everything has been seen
- **THEN** no card shows on Home

#### Scenario: Past day selected
- **WHEN** the user selects yesterday
- **THEN** the card is hidden until today is selected again

### Requirement: Home card goes away
The Home card SHALL disappear for good for that recap or connection when the user opens it, dismisses it, or 14 days after it first showed.

#### Scenario: Dismissed
- **WHEN** the user taps the X on the recap card
- **THEN** the card is not shown again for that recap, also after a restart

#### Scenario: Ignored
- **WHEN** 14 days have passed since the card first showed
- **THEN** it is no longer shown

### Requirement: Home card and support banner never together
The support banner SHALL NOT show while an Insights card is on Home.

#### Scenario: Both could show
- **WHEN** the support banner is due and a new recap card is showing
- **THEN** only the recap card shows, and the banner's schedule is unchanged

### Requirement: Calendar card is always there
The Calendar page SHALL show an Insights card under its title at all times. It SHALL carry a "New" tag while a recap or connection is unseen by a user with Plus.

#### Scenario: New recap
- **WHEN** a recap is unseen
- **THEN** the card names the recap and shows the "New" tag

#### Scenario: Nothing new
- **WHEN** everything has been seen
- **THEN** the card shows without the tag and still opens Insights

### Requirement: Connections section on habit details
The habit details page SHALL show up to 3 connections of that habit, or say why there are none.

#### Scenario: Habit has a connection
- **WHEN** Read has a connection with Walk
- **THEN** the details page of Read shows it, and tapping it opens the connection

#### Scenario: Too few days
- **WHEN** the habit has no partner with 28 shared planned days
- **THEN** the section says there are not enough days yet and shows the count of the closest partner out of 28

#### Scenario: Any-day habit
- **WHEN** the habit is planned a number of times a week or month without fixed days
- **THEN** the section says connections work with fixed days

#### Scenario: Enough days, nothing found
- **WHEN** the habit has enough shared days and no connection
- **THEN** the section says nothing stands out so far

### Requirement: Opening Insights marks news as seen
Opening the Insights page SHALL mark the current recap and connections as seen on this device.

#### Scenario: New tag clears
- **WHEN** the user opens Insights and returns to the Calendar
- **THEN** the "New" tag is gone and no Home card shows for them

### Requirement: States for new and returning users
The Insights page SHALL explain what will appear and when, instead of showing empty charts or 0 %. It SHALL NOT promise that a connection will be found.

#### Scenario: First weeks
- **WHEN** no month has finished since the user started
- **THEN** the page gives the date of the first recap and shows progress towards 28 days

#### Scenario: Back after an unused month
- **WHEN** last month has no logged days and earlier months do
- **THEN** the page says nothing was logged, gives the date of the next recap, and still shows past recaps

### Requirement: Local state only
Seen, dismissed and hidden flags SHALL stay on the device, and calculating insights SHALL NOT send any data anywhere.

#### Scenario: Offline
- **WHEN** the device has no connection
- **THEN** all insights work as usual
