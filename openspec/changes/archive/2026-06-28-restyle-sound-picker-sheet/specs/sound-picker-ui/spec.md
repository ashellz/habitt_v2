## ADDED Requirements

### Requirement: Sound picker uses the standard app bottom-sheet presentation

The sound picker SHALL be presented as a bottom sheet matching the app's standard pattern (as used by the language sheet): the app background color, the standard scrim, scroll-controlled height constrained to the standard maximum, and a scrollable body. It SHALL NOT use the previous floating bordered-card styling.

#### Scenario: Opening the picker
- **WHEN** the user opens the sound picker from notification settings or a habit
- **THEN** it appears as a bottom sheet with the app background and standard scrim, sized to the standard maximum sheet height and scrollable when its content overflows

### Requirement: Sound picker has a top bar with back control, title, and Done button

The picker SHALL show a top bar with a left-aligned back control, a centered title, and a right-aligned "Done" button (styled like the habit sheet's top-right button). Both the back control and the Done button SHALL only close the sheet — neither performs any additional action (selection is already applied on tap).

#### Scenario: Closing via the back control
- **WHEN** the user taps the back control in the top bar
- **THEN** the sheet closes and the most recently selected option is kept (see apply-on-tap)

#### Scenario: Closing via the Done button
- **WHEN** the user taps the Done button in the top-right corner
- **THEN** the sheet closes and nothing else happens (the selection was already applied on tap)

### Requirement: Options are pill rows without a leading icon

Each option SHALL be a pill-shaped row showing the option's label on the left and a selection check on the right. Options SHALL NOT show a leading icon (the language sheet's flag slot is removed entirely, not replaced). The currently selected option SHALL be visually distinguished (tinted fill/border) and its check SHALL be shown with the same animated transition used by the language option rows.

#### Scenario: Rendering an option row
- **WHEN** the option list is displayed
- **THEN** each row shows only its label and a right-aligned check, with no leading icon

#### Scenario: Selected option is highlighted
- **WHEN** an option is the selected one
- **THEN** that row is tinted and shows the animated check, while unselected rows show no check

### Requirement: Selection applies on tap with live preview

Tapping an option SHALL immediately make it the selected option, report the selection to the caller, and play the in-app preview for previewable sounds. There SHALL be no separate confirm button. Options that are not previewable (System Default, "Use global default") SHALL stop any preview rather than play one.

#### Scenario: Tapping a stock sound
- **WHEN** the user taps a numbered sound or the App Default
- **THEN** it becomes selected, the caller is notified of the new key, and that sound previews in-app

#### Scenario: Tapping a non-previewable option
- **WHEN** the user taps System Default or "Use global default"
- **THEN** it becomes selected, the caller is notified, and any playing preview stops (nothing new plays)

#### Scenario: No bottom confirm button
- **WHEN** the picker is open
- **THEN** there is no bottom confirm/OK button; selection happens by tapping options, and the top-right Done button (or back control) only closes the sheet

### Requirement: Picker reports selection via a callback

The picker SHALL report the chosen key to its caller through a callback invoked on each tap, rather than returning a single value when the sheet closes. The caller stores the choice in its own draft (deferred-save), so the picker itself SHALL NOT change the global sound or a habit's sound directly.

#### Scenario: Caller receives each selection
- **WHEN** the user taps options in the picker
- **THEN** the caller's callback is invoked with each chosen key and updates its draft accordingly

#### Scenario: Inherit option maps to the caller's draft
- **WHEN** the picker offers "Use global default" and the user taps it
- **THEN** the caller is notified with the inherit key and clears its per-habit override (stores null)

### Requirement: Option set and ordering are preserved

The picker SHALL present the same options and ordering as before the restyle: App Default first, then System Default, then the numbered stock sounds; and, when opened for a habit, a "Use global default" (inherit) option in addition. Display names SHALL continue to use the existing localized naming (App Default, System Default, position-based "Sound N").

#### Scenario: Global picker option order
- **WHEN** the picker is opened for the global default (no inherit option)
- **THEN** it lists App Default, then System Default, then the numbered sounds in order

#### Scenario: Per-habit picker includes inherit
- **WHEN** the picker is opened for a habit
- **THEN** it additionally offers "Use global default" alongside the same App Default / System Default / numbered options
