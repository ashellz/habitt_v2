# Spec Delta

## MODIFIED Requirements

### Requirement: Weekly check-in sheet shows all suggestions at once

The app SHALL collect every habit's suggestion into one sheet. The sheet SHALL show when the app is opened or resumed while no other sheet is open, at least 7 days after it was last shown, and only if there is at least one suggestion. When there is nothing to suggest, the 7-day clock SHALL NOT restart. Each card SHALL show:
- the habit's icon and name;
- the reason;
- the last 14 days with how much was logged on each, against the current and the suggested goal;
- the current and suggested value;
- Keep, labelled with the current goal, and Lower or Raise actions, and Undo after either.

The sheet SHALL offer Apply all, and a close action that records nothing.

#### Scenario: Several suggestions

- **WHEN** three habits have suggestions and the sheet was last shown 8 days ago
- **THEN** one sheet SHALL show three cards

#### Scenario: Nothing to suggest

- **WHEN** no habit has a suggestion on an app open
- **THEN** no sheet SHALL show and the last-shown date SHALL NOT change

#### Scenario: Too soon

- **WHEN** the sheet was shown 3 days ago and suggestions exist
- **THEN** the sheet SHALL NOT show

#### Scenario: Goal too high

- **WHEN** Reading's goal is 30 min and most of the last 14 days were near 20 min
- **THEN** the card SHALL show those days below the 30 min goal and the suggested goal near them

## ADDED Requirements

### Requirement: Lighter day in the habit's details
From 20:25 on, the details of a habit that qualifies for a lighter day SHALL offer it, also after its sheet was closed, and open the same sheet.

#### Scenario: Sheet closed
- **WHEN** the user closed Reading's evening sheet and opens Reading's details at 21:00
- **THEN** the details offer to lower today's goal

### Requirement: Suggestions also show in Insights
Insights SHALL show every goal suggestion in one section, on the same card and with the same rules, values and cooldowns as the weekly sheet. Apply or Keep in one place SHALL count in the other. Showing it in Insights SHALL NOT restart the weekly sheet's 7-day clock.

#### Scenario: Answered in Insights
- **WHEN** the user applies Reading's suggestion in Insights and the weekly sheet is due
- **THEN** the sheet has no card for Reading, and doesn't show if there are no others

#### Scenario: Slipping habit with a suggestion
- **WHEN** Meditation is slipping and has a suggestion to lower its goal
- **THEN** Insights shows that suggestion under "Goals to adjust" instead of inventing another one

#### Scenario: Without Plus
- **WHEN** the user doesn't have Plus
- **THEN** the weekly sheet works as before
