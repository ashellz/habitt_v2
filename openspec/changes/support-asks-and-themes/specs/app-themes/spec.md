## ADDED Requirements

### Requirement: Theme catalog changes only the accent
The system SHALL provide a catalog of themes, each with a light and a dark accent set (main colour, button gradient pair, optional on-main colour). Selecting a theme SHALL change only the accent role. Neutral colours, semantic colours (fail, error, mid), the streak orange family and brand surfaces SHALL be identical in every theme.

#### Scenario: Neutrals unchanged
- **WHEN** the user switches from the Habitt theme to any other theme
- **THEN** background, text, border, field, fail, error and streak-orange colours are unchanged

### Requirement: Habitt is the default and is unchanged
The catalog SHALL include a "Habitt" theme equal to the current brand constants (light and dark) and SHALL use it as the default and as the first entry. With Habitt selected the app SHALL render identically to the version before this change.

#### Scenario: Fresh install
- **WHEN** a new user has not chosen a theme
- **THEN** the Habitt theme is active

#### Scenario: Returning to the default
- **WHEN** the user selects Habitt after another theme
- **THEN** every accent colour equals the original brand constant

### Requirement: Brand guardrails for accents
Every theme accent SHALL keep a hue distance of at least 35° from the fail colour and from the amber/streak band, SHALL have a contrast against the background and an on-main contrast not lower than the Habitt theme in both light and dark mode, and SHALL be tested over the whole catalog.

#### Scenario: Reserved hue
- **WHEN** a catalog entry has an accent hue within the guardrail of red or amber
- **THEN** the catalog test fails

#### Scenario: Contrast floor
- **WHEN** a catalog entry's contrast is lower than Habitt's in either mode
- **THEN** the catalog test fails

### Requirement: Themes are free and applied live
All themes SHALL be selectable by everyone with no locking. A selection SHALL be persisted locally, SHALL animate with the existing colour transition, and SHALL apply without restarting the app. Accent-coloured assets (check marks, arrows, view icons, calendar ramps, tints) SHALL follow the selected accent.

#### Scenario: Live change
- **WHEN** the user selects a theme in light or dark mode
- **THEN** all accent-coloured elements transition to the new accent and the choice survives an app restart

#### Scenario: Accent-coloured assets
- **WHEN** a non-default theme is active
- **THEN** SVG check marks and the consistency calendar use the selected accent rather than the Habitt green

### Requirement: Brand surfaces keep the brand
The paywall, the Profile support card artwork, the app icon, the splash screen and onboarding artwork SHALL remain Habitt green regardless of the selected theme.

#### Scenario: Paywall under another theme
- **WHEN** a non-default theme is active and the support page opens
- **THEN** the support page keeps its Habitt green appearance

### Requirement: Everyone starts on Habitt
The system SHALL NOT migrate any legacy `accent_name`. Every user, new or existing, SHALL start on the Habitt theme, and an unknown or missing stored theme id SHALL fall back to Habitt.

#### Scenario: Existing user after update
- **WHEN** an existing user opens the app after the update without having chosen a theme
- **THEN** the Habitt theme is active and the app looks exactly as before

#### Scenario: Unknown stored id
- **WHEN** the stored theme id is not in the catalog
- **THEN** the Habitt theme is used

### Requirement: Theme picker
The Appearance settings SHALL show the themes as swatch chips rendered in the current light/dark mode, with the selected theme clearly marked, below the mode selector, followed by the small permanent "Support Habitt" row unless asks are hidden.

#### Scenario: Selection
- **WHEN** the user taps a swatch
- **THEN** that theme becomes active and its swatch shows the selected state
