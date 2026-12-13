## Context

Habitt stores each habit's name as a single `String name` field on the `Habit` model. There is no mechanism to store alternate names for other languages. When a user switches the app language, every habit still displays the name from the language it was created in.

The app already has a `LanguageOption` enum (5 locales: en, bs, de, es, it) and a `LanguageProvider` that tracks the active locale. Habit serialization uses a hand-written `toJson` / `fromJson` pair alongside Hive storage. `PreferencesProvider` is the established home for user-facing toggles (persisted via SharedPreferences). The `preferences_settings.dart` widget renders these toggles in the settings UI.

## Goals / Non-Goals

**Goals:**
- Store per-locale name overrides on `Habit` as `Map<String, String> localizedNames` (locale code → name).
- `habit.name` remains the universal language-agnostic fallback — the feature is purely additive and opt-in.
- Expose `habit.resolvedName(String? localeCode)` that returns the localized name when available, falling back to `habit.name`.
- Add a round translate-icon button next to the habit name field in `HabitSheet` that opens `HabitNameLocalizationSheet`.
- `HabitNameLocalizationSheet`: styled like `AppLanguageSheet`; lists **all 5 languages** (including the active one); rows expand accordion-style for inline name entry; changes committed directly to `StateProvider`.
- Settings toggle **"Auto-assign habit names to localization"** in `Preferences` widget (off by default): when on, saving a habit also writes `localizedNames[activeLocale] = habit.name` automatically.
- All habit name display sites use `resolvedName`.

**Non-Goals:**
- Auto-translating names via an external API.
- Supporting locales beyond the existing 5 `LanguageOption` values.
- A tip/onboarding banner.

## Decisions

### 1. No auto-seeding by default
`habit.name` is the universal fallback for every locale. `localizedNames` is a purely opt-in override map. Renaming a habit always changes `habit.name` (which is what all locales without an explicit entry see). This means no surprise "name revert" when switching languages for users who never touch the localization sheet.

The optional **auto-seed toggle** (in Settings) changes this: when enabled, every save additionally writes `localizedNames[activeLocale] = habit.name`, so the active-language entry is always kept explicit in the map. Users who understand the feature and want full per-language control can turn this on. The setting is disabled by default and shown with a brief explanation.

### 2. Settings toggle lives in `PreferencesProvider` + `Preferences` widget
Pattern is identical to `showStreakBadge`: a `bool _autoSeedHabitNames = false` field in `PreferencesProvider`, persisted under key `'autoSeedHabitNames'`, with a `toggleAutoSeedHabitNames()` method. The `Preferences` widget adds a new row below the existing ones with a title and a 1–2 line description (English only for now) and a `NewDefaultSwitch`.

### 3. Translate icon button — `NewCircleButton` with secondary color
No translate SVG currently exists. A new `translate.svg` (speech-bubble-with-character icon) must be added to `assets/images/new-svg/`. The button in `HabitSheet` uses `NewCircleButton` (from `lib/widgets/default/new_circle_button.dart`) with `color: cp.secondaryButton` and `textColor: cp.text`, placed adjacent to the `NewDefaultTextField` rather than as a suffix widget inside it. `NewCircleButton` handles Liquid Glass automatically on supported iOS versions.

### 4. `HabitNameLocalizationSheet` shows all 5 languages (including active)
Unlike the original plan, the active locale is **not** excluded. Users may want to explicitly set the active-language name in the map too (e.g. when auto-seed is off and they want language-switching to work). Showing all languages is consistent and avoids confusion about which ones appear.

Row styling: same pill container as `LanguageOptionWidget` but trailing widget is a **chevron SVG** (`assets/images/new-svg/dropdown.svg`) instead of a checkmark. Rows with an existing override in `sp.habitLocalizedNames` are highlighted (tint + border). Tapping expands an inline `NewDefaultTextField` pre-filled with the existing override; only one row expanded at a time.

### 5. Sheet writes directly into `StateProvider` — no return value
Changes are committed to `sp.habitLocalizedNames` when the user confirms each language row (tick button or keyboard submit). Done button and swipe-dismiss both close without a dialog — committed entries stay in `StateProvider`. Back button shows a `NewDefaultDialog` only if there is uncommitted in-flight text in the currently open row.

### 6. `StateProvider` — `habitLocalizedNames` field
Add `Map<String, String> habitLocalizedNames = {}`. Reset in `reset()`. Populated from `habit.localizedNames` in `_setEditInitialValues`. In `_saveHabit`, write to `habit.localizedNames`; if `PreferencesProvider.autoSeedHabitNames` is true, also merge `{activeLocale: habit.name}` into the map before saving.

## Risks / Trade-offs

- **New SVG asset required** — `translate.svg` must be sourced and added; regenerate `assets.dart` if the project uses it.
- **Hive adapter regeneration** — adding `localizedNames` field requires `build_runner`. Field defaults to `{}` so no migration needed for existing habits.
- **Merge / backup** — `mergeWith` on `Habit` must handle `localizedNames` via the existing `resolve()` helper.
- **Display sites** — several call sites use `habit.name` directly; all need updating to `resolvedName(localeCode)`.
