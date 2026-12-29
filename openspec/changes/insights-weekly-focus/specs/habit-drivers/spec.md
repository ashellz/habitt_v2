# Spec Delta

## Purpose

Finds the one habit that goes with clearly better days for all the user's other habits, so they know where effort is likely to count most.

## ADDED Requirements

### Requirement: Which habit drives the days
Insights SHALL compare each fixed-day habit with all other habits planned on the same logged days, over the 180 days before the 1st of this month. It SHALL name at most one habit: of those that meet the rules below the one that carries the most habits, then the one with the largest difference between the completion of the others on days with it and on days without it.

#### Scenario: One habit lifts the rest
- **WHEN** 84 % of the other habits are completed on days with Push-ups and 41 % on days without
- **THEN** Insights names Push-ups and shows both numbers

#### Scenario: All links equally strong
- **WHEN** Push-ups goes with every other habit about equally, so that no single pair stands out
- **THEN** Push-ups is still named

#### Scenario: A rarer habit on the same days
- **WHEN** Squats is only done on days with Push-ups, and Push-ups goes with more habits
- **THEN** Push-ups is named, also when the difference with Squats is larger

### Requirement: Only a clear driver is named
A driver SHALL need at least 15 days with it and 15 without it, a difference of at least 20 points that is unlikely to be chance and points the same way in both halves of the period, and at least 12 points more than the average difference of the user's other habits. It SHALL carry at least 3 habits and at least half of those that can be compared with it. A carried habit is done at least 20 points more often on days with the driver, over at least 28 shared days, unlikely to be chance and in both halves of the period.

#### Scenario: Good and bad days overall
- **WHEN** all habits rise and fall together because the user has good and bad days
- **THEN** no habit is named

#### Scenario: Too few other habits
- **WHEN** fewer than 3 other habits are planned on those days
- **THEN** no habit is named

### Requirement: The driver rule is reliable
In simulated histories without a driver, at most 10 % of users SHALL ever see one in 18 monthly checks, with and without good and bad days overall.

#### Scenario: Checked in a test
- **WHEN** 1,000 users with unrelated habits and 1,000 with good and bad days are simulated
- **THEN** at most 100 of each are ever shown a driver

### Requirement: No claim about the cause
The text SHALL say what happens on the same days and SHALL NOT say in any language that one habit causes the others or that they will follow by themselves.

#### Scenario: Wording
- **WHEN** Push-ups is the driver
- **THEN** the text says that better days go with Push-ups and offers it as something to try

### Requirement: Page of the driver
The driver card SHALL open a page that shows the habits it carries, and no others, on days with the driver and on days without it. Connections between the driver and a habit it carries SHALL show only there, all others in the Connections section. Without a driver the section SHALL be left out, or say what is still missing while there are too few days.

#### Scenario: No driver but a connection
- **WHEN** no habit is a driver and Read goes with Walk
- **THEN** there is no driver section and the connection shows under Connections

### Requirement: The driver comes first
As the week's idea the driver SHALL be one card with the habits it carries and the button that starts it, not two. Otherwise its card SHALL follow the focus section, or open the page while there is no focus, result or idea.

#### Scenario: Nothing in focus
- **WHEN** Push-ups is the driver, done on 60 % of its days, and no focus is running
- **THEN** the first card, under "What drives your days", offers Push-ups as the focus

#### Scenario: Another habit in focus
- **WHEN** Read is the focus and the user opens the driver's page
- **THEN** "Make it my focus" is disabled and the text below names Read and the day its focus ends

#### Scenario: The driver is the focus
- **WHEN** the user opens the driver's page on day 5 of its focus
- **THEN** the page says that it is the focus, day 5 of 14, without a button
