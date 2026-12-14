## ADDED Requirements

### Requirement: Habit stores per-locale name overrides
The `Habit` model SHALL include a `Map<String, String> localizedNames` field (locale code → name string). This field SHALL default to an empty map for new and existing habits. It SHALL be persisted via Hive and included in the `toJson` / `fromJson` backup serialization. The `mergeWith` method SHALL merge `localizedNames` using last-write-wins semantics consistent with other fields.

#### Scenario: New habit has empty localizedNames by default
- **WHEN** a habit is created without specifying `localizedNames`
- **THEN** `habit.localizedNames` is an empty map `{}`

#### Scenario: Existing habit loaded from Hive without localizedNames key
- **WHEN** a habit stored before this feature is loaded from Hive or JSON
- **THEN** `habit.localizedNames` defaults to `{}` with no crash or data loss

#### Scenario: LocalizedNames round-trips through JSON backup
- **WHEN** a habit with `localizedNames: {'de': 'Laufen'}` is serialized to JSON and deserialized
- **THEN** the resulting habit has `localizedNames: {'de': 'Laufen'}`

---

### Requirement: Habit name resolves to the active locale
The `Habit` model SHALL expose a `resolvedName(String? localeCode)` method. The method SHALL return `localizedNames[localeCode]` if that entry is non-null and non-empty, otherwise it SHALL return `habit.name`. `habit.name` remains the language-agnostic fallback at all times.

#### Scenario: Locale override exists and is non-empty
- **WHEN** `localeCode` is `'de'` and `localizedNames['de'] == 'Laufen'`
- **THEN** `resolvedName('de')` returns `'Laufen'`

#### Scenario: No override for the active locale
- **WHEN** `localeCode` is `'es'` and `localizedNames` has no `'es'` key
- **THEN** `resolvedName('es')` returns `habit.name`

#### Scenario: Null locale code falls back to habit.name
- **WHEN** `localeCode` is `null`
- **THEN** `resolvedName(null)` returns `habit.name`

---

### Requirement: Settings toggle for auto-seeding habit names
`PreferencesProvider` SHALL include a `bool autoSeedHabitNames` field, defaulting to `false`, persisted under key `'autoSeedHabitNames'` via SharedPreferences, with a `toggleAutoSeedHabitNames()` method. The `Preferences` settings widget SHALL render this toggle as a row with a title and a short description (English only) explaining that enabling it automatically saves the habit name for the current language each time the habit is saved. The toggle SHALL use `NewDefaultSwitch` consistent with other preference toggles.

#### Scenario: Default value is false
- **WHEN** the app is installed fresh or the preference key is absent
- **THEN** `PreferencesProvider.autoSeedHabitNames` is `false`

#### Scenario: Toggle persists across restarts
- **WHEN** the user enables auto-seeding and restarts the app
- **THEN** `autoSeedHabitNames` is `true`

---

### Requirement: Auto-seeding writes active-locale entry on save when enabled
When a habit is saved (create or edit) and `PreferencesProvider.autoSeedHabitNames` is `true`, the system SHALL additionally write `habit.localizedNames[activeLocale] = habit.name` before persisting. When `autoSeedHabitNames` is `false`, `localizedNames` is written as-is from `StateProvider` with no automatic entries added.

#### Scenario: Auto-seed off — save does not add locale entry
- **WHEN** `autoSeedHabitNames` is `false` and the user saves a habit named `'Running'` in English
- **THEN** `habit.localizedNames` does not contain an `'en'` key (unless the user added it manually)

#### Scenario: Auto-seed on — save adds active-locale entry
- **WHEN** `autoSeedHabitNames` is `true` and the user saves a habit named `'Running'` in English
- **THEN** `habit.localizedNames['en'] == 'Running'`

---

### Requirement: HabitSheet shows a round translate button next to the habit name field
The habit name area in `HabitSheet` SHALL display a small round button using `cp.secondaryButton` as background color, containing the `translate.svg` icon centered inside. The button SHALL be positioned adjacent to (not inside) the `NewDefaultTextField`. Tapping it SHALL open `HabitNameLocalizationSheet` as a modal bottom sheet.

#### Scenario: Translate button opens localization sheet
- **WHEN** the user taps the round translate button
- **THEN** `HabitNameLocalizationSheet` opens as a modal bottom sheet

---

### Requirement: HabitNameLocalizationSheet layout and header
`HabitNameLocalizationSheet` SHALL be structured like `AppLanguageSheet`: `ConstrainedBox` → `SingleChildScrollView` → padded `Column`. The top section SHALL contain a back button (left), a centered title text, and a `NewDefaultButton.primarySmall` Done button (right). Below the top section, a title `Text` and a secondary description `Text` SHALL explain the per-language name feature (English only for now).

#### Scenario: Sheet renders header content
- **WHEN** `HabitNameLocalizationSheet` opens
- **THEN** it shows a title, a description, and all 5 language rows

#### Scenario: Done button closes the sheet
- **WHEN** the user taps Done
- **THEN** the sheet closes and all committed changes in `StateProvider` are preserved

---

### Requirement: HabitNameLocalizationSheet shows all 5 language rows
The sheet SHALL display all 5 `LanguageOption` values (including the currently active locale). Each row SHALL use the same pill-container style as `LanguageOptionWidget` but with a chevron SVG (`dropdown.svg`) as the trailing icon instead of a checkmark. A row with an existing entry in `sp.habitLocalizedNames` SHALL be highlighted (border tint) and SHALL display the stored override name in a secondary text style. Tapping a row SHALL expand it; only one row SHALL be expanded at a time.

#### Scenario: All 5 languages are shown including the active one
- **WHEN** the active locale is `'en'`
- **THEN** the sheet shows rows for English, Bosnian, German, Spanish, and Italian

#### Scenario: Row with override is highlighted and shows override text
- **WHEN** `sp.habitLocalizedNames['de'] == 'Laufen'`
- **THEN** the German row is highlighted and displays `'Laufen'` in a secondary style

#### Scenario: Only one row expanded at a time
- **WHEN** German is expanded and the user taps Spanish
- **THEN** German collapses and Spanish expands

---

### Requirement: Expanded row allows saving or clearing a locale name
When a language row is expanded, a `NewDefaultTextField` SHALL appear below it pre-filled with any existing override. A confirm action (tick icon button or keyboard submit) SHALL write the entered text into `sp.habitLocalizedNames[localeCode]` and collapse the row. A clear icon button SHALL remove `localeCode` from `sp.habitLocalizedNames` and collapse the row.

#### Scenario: User saves a new override
- **WHEN** the user types `'Correr'` in the Spanish row and taps confirm
- **THEN** `sp.habitLocalizedNames['es'] == 'Correr'` and the row collapses

#### Scenario: User clears an existing override
- **WHEN** the user taps clear on the German row that has `'Laufen'`
- **THEN** `'de'` is removed from `sp.habitLocalizedNames` and the row collapses

---

### Requirement: Back button guards uncommitted in-flight edits only
The back button SHALL close the sheet immediately if there are no in-flight edits (no expanded row, or the expanded row's field is unchanged). If the expanded row has unsaved text that differs from the stored value, pressing back SHALL show a `NewDefaultDialog` asking to discard; confirming closes the sheet, cancelling returns to it. Swipe-to-dismiss SHALL always close without a dialog.

#### Scenario: Back with no in-flight changes closes immediately
- **WHEN** no row is expanded and the user taps back
- **THEN** the sheet closes without a dialog

#### Scenario: Back with uncommitted text shows discard dialog
- **WHEN** the user has typed in an expanded row but not confirmed and taps back
- **THEN** a dialog asks to discard; choosing Discard closes the sheet

#### Scenario: Swipe dismiss never shows dialog
- **WHEN** the user swipes the sheet down regardless of in-flight edits
- **THEN** the sheet closes without a dialog; committed entries in StateProvider are preserved

---

### Requirement: StateProvider tracks localizedNames during habit editing
`StateProvider` SHALL include a `Map<String, String> habitLocalizedNames` field, reset to `{}` in `reset()`, populated from `habit.localizedNames` in `_setEditInitialValues`, and written to the habit in `_saveHabit` (with the optional auto-seed merge when the preference is on).

#### Scenario: Edit mode populates from habit
- **WHEN** HabitSheet opens in edit mode for a habit with `localizedNames: {'de': 'Laufen'}`
- **THEN** `sp.habitLocalizedNames` equals `{'de': 'Laufen'}`

#### Scenario: Save with auto-seed off preserves only manually set entries
- **WHEN** `autoSeedHabitNames` is `false` and `sp.habitLocalizedNames == {'de': 'Laufen'}` in English
- **THEN** saved habit has `localizedNames: {'de': 'Laufen'}` with no `'en'` entry

#### Scenario: Save with auto-seed on adds active-locale entry
- **WHEN** `autoSeedHabitNames` is `true`, active locale is `'en'`, habit name is `'Running'`, and `sp.habitLocalizedNames == {'de': 'Laufen'}`
- **THEN** saved habit has `localizedNames: {'de': 'Laufen', 'en': 'Running'}`

---

### Requirement: All habit name display sites use resolvedName
Every UI location that renders a habit's display name SHALL call `habit.resolvedName(localeCode)` instead of `habit.name`. The `localeCode` SHALL be obtained from `LanguageProvider.locale?.languageCode`.

#### Scenario: Habit name shown in correct language after locale switch
- **WHEN** the active language is switched to German and the habit has `localizedNames['de'] == 'Laufen'`
- **THEN** all habit list views and detail views display `'Laufen'`

#### Scenario: Habit name falls back when no override exists
- **WHEN** the active language is switched to Spanish and the habit has no Spanish override
- **THEN** habit list views display the original `habit.name`
