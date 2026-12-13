## Why

Users who use the app in multiple languages find that their habit names are always stored in the language they were created in, leading to a jarring experience when switching languages. This feature lets users define habit names per language so the app always shows the right name for the active locale.

## What Changes

- The `Habit` model gains a new optional field `localizedNames: Map<String, String>` (locale code → name) alongside the existing `name` field.
- The habit name text field in `HabitSheet` gets a suffix "+" button that opens a new `HabitNameLocalizationSheet` bottom sheet.
- `HabitNameLocalizationSheet` lets the user pick a supported language (excluding the currently active one) and enter a translated name for the habit.
- When resolving the display name of a habit, the app checks `localizedNames` for the current locale first, falling back to `habit.name`.
- All places that render a habit's name (home page, habit details, streak views, stats, etc.) are updated to use the resolved name.

## Capabilities

### New Capabilities

- `habit-name-localization`: Store and manage per-locale habit name overrides, with a UI to add/edit them from the habit sheet and automatic name resolution based on the active language.

### Modified Capabilities

<!-- none — existing habit display behavior is extended, not changed at the spec level -->

## Impact

- **`lib/models/habit.dart`** — add `localizedNames` Hive field; regenerate adapters.
- **`lib/widgets/sheets/habit_sheet.dart`** — add suffix button on habit name field, wire up localization sheet.
- **New file** `lib/widgets/sheets/habit_name_localization_sheet.dart` — language picker + name input sheet.
- **`lib/providers/habit_provider.dart` / display helpers** — name resolution logic (`resolvedName(locale)`).
- All habit name display sites (home widgets, details page, stats) — use resolved name.
- **Hive code generation** — must run `build_runner` after model change.
- **No new third-party dependencies.**
