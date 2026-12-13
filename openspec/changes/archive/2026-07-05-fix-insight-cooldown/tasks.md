## 1. Lower-target grace gate (Layer 2)

- [x] 1.1 In `lib/util/habit_strength_calculator.dart`, in `getActionableInsight`, add a `missedTwiceInARow` check (`dailyValues.length >= 2 && dailyValues[n-1] < 1.0 && dailyValues[n-2] < 1.0`) and only return `HabitStrengthInsight.startSmall` when the drop threshold AND the gate both hold; otherwise fall through to the `pushHarder`/`stayConsistent` logic.
- [x] 1.2 Verify the fall-through path cannot mis-classify a big-drop habit as `pushHarder` (high-strength/low-variance/non-negative-trend guard already prevents it).

## 2. Apply cooldown (Layer 3)

- [x] 2.1 In `lib/util/insight_sheet_flow.dart` `_applyRecommendation`, set `updated.insightPopstonedUntil = DateTime.now().add(const Duration(days: 7))` on the copy before `habitProvider.updateHabit(updated)`.
- [x] 2.2 In `_applyOptionalPushHarderUpdate`, set the same 7-day `insightPopstonedUntil` on the copy before `updateHabit`.
- [x] 2.3 Confirm the applied cooldown is read by the existing `insightPopstonedUntil` guard at the top of `_evaluateAndMaybeShowInsight` (suppresses all insight types for that habit).

## 3. Persist the "Later" snooze (Layer 3)

- [x] 3.1 In `lib/util/insight_sheet_flow.dart` `onSecondaryButtonPressed`, replace the direct `candidate.habit.insightPopstonedUntil = ...` mutation with a persisted update: `habitProvider.updateHabit(candidate.habit.copy()..insightPopstonedUntil = DateTime.now().add(const Duration(days: 3)))`, then `Navigator.pop`.
- [x] 3.2 Ensure a `HabitProvider` reference is available in that scope (via `context.read<HabitProvider>()`), guarding for `context.mounted` as the surrounding handlers do.

## 4. Tests

- [x] 4.1 Unit tests for `getActionableInsight`: single most-recent lapse with a qualifying drop → NOT `startSmall`; two consecutive not-completed days with a qualifying drop → `startSmall`; two lapses without a qualifying drop → not `startSmall`; fewer than two entries → not `startSmall`.
- [x] 4.2 Test that partial under-target days (daily value below 1.0 but above 0) count as "not completed" for the gate.
- [~] 4.3 Widget/unit test that applying a recommendation sets `insightPopstonedUntil` ~7 days out — SKIPPED: no widget/provider/Hive test harness exists in this repo; flow logic is behind private methods + full dialog flow.
- [~] 4.4 Test that the "Later" action persists `insightPopstonedUntil` via the provider — SKIPPED: same reason as 4.3.

## 5. Verification

- [x] 5.1 `flutter analyze` clean on changed files (only pre-existing `info` lints); calculator tests pass. Note: 4 unrelated tests fail on `main` before this change (text-service / notification-builder).
- [~] 5.2 Manual smoke — left to the user (no change to this behavior beyond the fixes above).
