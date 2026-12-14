## ADDED Requirements

### Requirement: Visual emoji picker opens on icon button tap
The system SHALL present an `EmojiPicker` widget inside a `showGeneralDialog` overlay when the user taps the emoji icon button on the habit sheet. The overlay SHALL use a semi-transparent barrier (matching the app's existing dialog barrier color) with no visible dialog card behind the picker panel.

#### Scenario: Dialog opens
- **WHEN** the user taps the emoji icon button on the habit sheet
- **THEN** a `showGeneralDialog` overlay appears with the `EmojiPicker` rendered at the bottom of the screen

#### Scenario: Barrier dismisses dialog
- **WHEN** the user taps outside the picker panel (on the barrier)
- **THEN** the dialog closes and no emoji is applied

### Requirement: Tapping an emoji immediately applies it
The system SHALL close the emoji picker dialog and apply the selected emoji to the habit icon immediately upon tapping an emoji in the picker, with no additional confirmation step.

#### Scenario: Emoji selected
- **WHEN** the user taps any emoji in the picker grid
- **THEN** the dialog closes and the tapped emoji is set as the habit's icon path

#### Scenario: No double-tap or confirm required
- **WHEN** the user taps an emoji
- **THEN** no "confirm" button or secondary tap is required — the first tap is sufficient

### Requirement: Old text-input emoji dialog is removed
The system SHALL NOT present a text field for emoji entry. The file `lib/util/show_emoji_dialog.dart` and its associated localization keys (`enterEmojiTitle`, `enterEmojiDesc`) SHALL be deleted.

#### Scenario: No text field shown
- **WHEN** the emoji picker dialog is open
- **THEN** no text input field for typing an emoji is visible

#### Scenario: Removed localization keys
- **WHEN** the app is built
- **THEN** `enterEmojiTitle` and `enterEmojiDesc` keys are absent from all ARB files and do not cause compilation errors
