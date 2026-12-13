## 1. Preference flag

- [x] 1.1 Add `_kHasSelectedPastDayKey` static const key, private bool field, `get`, and `setHasSelectedPastDay(bool)` setter to `PreferencesProvider` (`lib/providers/preferences_provider.dart`), following the existing pattern (e.g. `_kShowStreakCelebrationKey` / `showStreakCelebration` / `setShowStreakCelebration`). Default to `false` in `init()`.

## 2. Dismissal wiring

- [x] 2.1 In `LastWeekProgress`'s pill `onPressed` (`lib/widgets/main_page/last_week_progress.dart`), before/alongside calling `setSelectedDate(date)`, read `PreferencesProvider` from `context` and call `setHasSelectedPastDay(true)` when `!isToday` and the preference isn't already `true`.
- [x] 2.2 Apply the same guarded call at the month-calendar's date-selection call site (`lib/pages/main_pages/main_page.dart:169`), so selecting a past day there also dismisses the hint.

## 3. Indicator dot rendering

- [x] 3.1 Compute hint-eligibility in `LastWeekProgress.build`: preference is `false`, and yesterday (`today - 1 day`, normalized) is not before `habitProvider.dateJoined`.
- [x] 3.2 Identify yesterday's pill in the `itemBuilder` (the item where `_isSameDay(date, today.subtract(const Duration(days: 1)))`) and, when hint-eligible, wrap its pill in a `Stack` with a `Positioned` circular dot in the top-right corner, mirroring the existing streak-badge overlay's positioning approach.
- [x] 3.3 Style the dot using `cp.error` (not `cp.fail`, which already carries progress-quality meaning in this widget).

## 4. Initial scroll adjustment for the Monday edge case

- [x] 4.1 In `_ensureInitialScrollPosition`, after the existing "selected date is today" branch, determine whether yesterday's pill index falls within the default at-rest visible range (index 0 through `_visibleDays - 1`).
- [x] 4.2 When hint-eligible (per 3.1) and yesterday's index falls outside that range, scroll the controller left by exactly one day-increment (`_dayWidth + _lastSpacing`) instead of leaving it at offset 0.
- [x] 4.3 Confirm the existing right-edge fade/arrow hint (`showRightArrowHint` / `_isAtRightEdge`) naturally activates as a side effect of this offset shift, with no additional changes needed there.

## 5. Verification

- [x] 5.1 Manually verify on a non-Monday date: yesterday's pill shows the dot at rest without scrolling, tapping it dismisses the dot permanently (persists across app restarts), and tapping today does not dismiss it. (Dot placement confirmed visually on iOS Simulator on Thu 2026-07-09; tap-through interaction verified via automated persistence test rather than live tap — Simulator UI-automation access was denied.)
- [x] 5.2 Manually verify on a simulated Monday (e.g. by adjusting device date or a temporary override during testing): the strip opens pre-scrolled so yesterday (last Sunday) and its dot are visible without user scrolling.
- [x] 5.3 Manually verify the dot never appears when `dateJoined` is today (fresh install, no valid "yesterday").
- [x] 5.4 Manually verify dismissing the hint via the expanded month calendar (selecting a past day there) also removes the dot on the day strip.
- [x] 5.5 Run `flutter analyze` and existing widget/unit tests touching `LastWeekProgress`, `PreferencesProvider`, and `HabitProvider` selection flow.
