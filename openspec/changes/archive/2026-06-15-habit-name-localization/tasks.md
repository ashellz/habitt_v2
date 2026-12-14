## 1. Asset — Add translate SVG

- [x] 1.1 Add `assets/images/new-svg/translate.svg` (speech-bubble-with-character icon)
- [x] 1.2 Register the asset in `pubspec.yaml` if not already covered by the directory glob

## 2. Habit Model — Add localizedNames field

- [x] 2.1 Add `Map<String, String> localizedNames` field to `Habit` with default `{}`
- [x] 2.2 Add `localizedNames` to the `Habit` constructor (optional, defaults to `{}`)
- [x] 2.3 Add `resolvedName(String? localeCode)` method: returns `localizedNames[localeCode]` if non-null/non-empty, else `name`
- [x] 2.4 Add `localizedNames` to `habit.copy()` as a deep copy: `Map.from(localizedNames)`
- [x] 2.5 Add `localizedNames` to `toJson` serialization
- [x] 2.6 Parse `localizedNames` in `fromJson` with null-safe fallback to `{}`
- [x] 2.7 Handle `localizedNames` in `mergeWith` / `updateFrom` using the existing `resolve()` helper (last-write-wins)
- [x] 2.8 Run `flutter pub run build_runner build --delete-conflicting-outputs` to regenerate Hive adapters

## 3. PreferencesProvider — Auto-seed toggle

- [x] 3.1 Add `bool _autoSeedHabitNames = false` field to `PreferencesProvider`
- [x] 3.2 Load it from SharedPreferences key `'autoSeedHabitNames'` in the constructor (default `false`)
- [x] 3.3 Add `bool get autoSeedHabitNames => _autoSeedHabitNames`
- [x] 3.4 Add `toggleAutoSeedHabitNames()` method that flips the value and persists it

## 4. Preferences widget — Auto-seed settings row

- [x] 4.1 Add a `Divider` + new row to `lib/widgets/settings/preferences_settings.dart` after the existing streak badge toggle
- [x] 4.2 Row contains: a `Column` with title `Text` ("Auto-assign habit names") and description `Text` (1–2 lines explaining the feature, English only), and a `NewDefaultSwitch` bound to `PreferencesProvider.autoSeedHabitNames` / `toggleAutoSeedHabitNames()`

## 5. StateProvider — Track localizedNames during editing

- [x] 5.1 Add `Map<String, String> habitLocalizedNames = {}` field to `StateProvider`
- [x] 5.2 Reset `habitLocalizedNames` to `{}` in `StateProvider.reset()`
- [x] 5.3 Populate `habitLocalizedNames` from `habit.localizedNames` in `_setEditInitialValues` (HabitSheet)

## 6. HabitSheet — Round translate button and save logic

- [x] 6.1 Add a `NewCircleButton` adjacent to the habit name `NewDefaultTextField`, passing `svgPath: 'assets/images/new-svg/translate.svg'`, `color: cp.secondaryButton`, and `textColor: cp.text`
- [x] 6.2 On tap, open `HabitNameLocalizationSheet` as a modal bottom sheet (sheet reads/writes `StateProvider` directly)
- [x] 6.3 In `_saveHabit` (create path): set `newHabit.localizedNames = Map.from(sp.habitLocalizedNames)`; if `PreferencesProvider.autoSeedHabitNames` is true, also set `newHabit.localizedNames[activeLocale] = newHabit.name`
- [x] 6.4 In `_saveHabit` (edit path): set `habit.localizedNames = Map.from(sp.habitLocalizedNames)`; if `PreferencesProvider.autoSeedHabitNames` is true, also set `habit.localizedNames[activeLocale] = habit.name`

## 7. HabitNameLocalizationSheet — New widget file

- [x] 7.1 Create `lib/widgets/sheets/habit_name_localization_sheet.dart` as a `StatefulWidget`
- [x] 7.2 Build top section: back button (left) + centered title `Text` + `NewDefaultButton.primarySmall` Done button (right)
- [x] 7.3 Add feature title `Text` and description `Text` below top section (English only)
- [x] 7.4 Build language list from all 5 `LanguageOption.values` (active locale is not excluded)
- [x] 7.5 Each row: pill-container style from `LanguageOptionWidget`; trailing `dropdown.svg` chevron; highlighted (border tint) when `sp.habitLocalizedNames` has an entry; existing override shown in secondary text style
- [x] 7.6 Track `String? _expandedLocale` — tapping a row toggles expansion (collapses any other open row)
- [x] 7.7 Expanded row shows `NewDefaultTextField` pre-filled with existing override; confirm tick button writes to `sp.habitLocalizedNames[localeCode]` and collapses; clear button removes the entry from `sp.habitLocalizedNames` and collapses
- [x] 7.8 Done button closes the sheet (no dialog); swipe-to-dismiss also closes without dialog
- [x] 7.9 Back button: if expanded row has uncommitted text differing from stored value, show `NewDefaultDialog` to discard; otherwise close immediately
- [x] 7.10 Wrap content in `ConstrainedBox` + `SingleChildScrollView` (same as `AppLanguageSheet`); account for keyboard bottom inset

## 8. Display sites — Use resolvedName everywhere

- [x] 8.1 Update `lib/widgets/habit_widget/habit_text.dart` to use `habit.resolvedName(localeCode)` (obtain `localeCode` from `LanguageProvider`)
- [x] 8.2 Update `lib/pages/other_pages/habit_details_page.dart` habit name references to use `resolvedName`
- [x] 8.3 Update `lib/services/habit_strength_insight_text_service.dart` to pass `resolvedName`
- [x] 8.4 Update `lib/util/insight_sheet_flow.dart` habit name reference to use `resolvedName`
- [x] 8.5 Update `lib/services/habit_notification_text_builder.dart` to use `resolvedName`
- [x] 8.6 Audit remaining display usages (`grep -rn "habit\.name"`) and update any missed UI sites
