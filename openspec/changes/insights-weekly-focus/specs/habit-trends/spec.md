# Spec Delta

## Purpose

Tells the user which habits go well and which are slipping, and on which weekday a habit usually fails, together with something they can do about it.

## ADDED Requirements

### Requirement: Slipping
A fixed-day habit SHALL be slipping when its completion in the last 28 days is at least 30 points below the 28 days before, and both halves of the last 28 days are below that earlier rate. It SHALL need at least 8 planned days in each period.

#### Scenario: Clear fall
- **WHEN** Meditation went from 80 % to 45 %
- **THEN** it is listed under slipping with both rates

#### Scenario: Away
- **WHEN** either period has fewer than 10 logged days
- **THEN** no habit is called slipping and the page says there are too few days, without blame

### Requirement: Slipping is rarely wrong
In simulated histories of 8 habits with steady rates, a habit SHALL be called slipping in at most 8 % of weeks.

#### Scenario: Checked in a test
- **WHEN** 1,000 users with steady habits are simulated for a year
- **THEN** at most 8 % of their weeks name a slipping habit

### Requirement: Going well
A fixed-day habit SHALL be going well when it is not slipping and was completed on at least 85 % of its planned days in the last 28, or rose by at least 30 points. Insights SHALL list up to 3, the largest rise first, and then the highest rate.

#### Scenario: Both lists
- **WHEN** Read is at 93 % and Meditation is slipping
- **THEN** Read is shown first under going well, then Meditation under slipping

#### Scenario: Nothing slips
- **WHEN** no habit is slipping
- **THEN** the page says so and shows no empty list

### Requirement: Once a week
Going well and slipping SHALL be calculated up to the last Sunday, so that they stay the same from Monday to Sunday unless a past day is edited.

#### Scenario: Wednesday
- **WHEN** the user misses a habit on Tuesday
- **THEN** the lists are the same on Wednesday as on Monday

### Requirement: Weekday that stands out
Insights SHALL name a weekday of a fixed-day habit when, over the 180 days before the 1st of this month, it was planned at least 8 times on that day, its completion there is at least 25 points below the other days in total and lower in both halves of the period, and this is unlikely to be chance given how many days and habits were compared.

#### Scenario: Weak Saturday
- **WHEN** Reading is completed on 85 % of the other days and 30 % of Saturdays
- **THEN** Insights shows both numbers for Reading

#### Scenario: Weak weekend
- **WHEN** both Saturday and Sunday stand out for a habit, and one of them is its weakest day
- **THEN** they are shown together as "Your weekends", against Monday to Friday, and are taken off together

#### Scenario: Every day is weak
- **WHEN** a habit is done on about 40 % of every weekday
- **THEN** no weekday is named

#### Scenario: In the habit's details
- **WHEN** a Plus user opens a habit with a weekday that stands out, also when Insights shows another habit's
- **THEN** its details show the pattern with the same offer

#### Scenario: Slightly weaker day
- **WHEN** a habit is at 80 % on Mondays and 85 % otherwise
- **THEN** nothing is shown

### Requirement: The weekday rule is reliable
In simulated histories without weekday differences, at most 10 % of users SHALL ever see a weekday named in 18 monthly checks.

#### Scenario: Checked in a test
- **WHEN** 1,000 users with 8 habits each are simulated
- **THEN** at most 100 are ever shown a weekday

### Requirement: Taking a weekday off
For a weekday that stands out Insights SHALL offer to take that day out of the habit's schedule, after showing the resulting days and asking. It SHALL be undoable and SHALL NOT change past days. It SHALL NOT suggest another time of day.

#### Scenario: Daily habit
- **WHEN** the user takes Saturdays off for a daily habit and confirms
- **THEN** it is planned on the six other days from then on, and earlier Saturdays keep their result

#### Scenario: Custom or monthly schedule
- **WHEN** the habit is planned by custom dates or days of the month
- **THEN** the pattern is shown without the offer
