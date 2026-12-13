## 1. Critical-day formula

- [x] 1.1 Add a helper in `lib/providers/habit_provider.dart` that computes `daysLeftInPeriod` for a weekly date (`8 - date.weekday`, consistent with the existing Monday-start `_weekKey`) and for a monthly date (`daysInMonth(date.year, date.month) - date.day + 1`).
- [x] 1.2 Add a helper (or inline check) that computes `owed = target - effectiveCompletedSoFar(habit, day)` for weekly and monthly, reusing the existing `_effectiveTimesCompletedThisWeek`/`_effectiveTimesCompletedThisMonth`.
- [x] 1.3 Add an `_isCriticalDay(habit, day)`-style check combining the two: critical when `owed >= daysLeftInPeriod`.

## 2. Wire critical-day logic into `_appearsOnDay`

- [x] 2.1 In `_appearsOnDay`'s weekly target-only branch (`selectedDaysAWeek` empty), keep the existing `completedSoFar < target` check when `day == today`; for any other day, return true only when the day is critical.
- [x] 2.2 Apply the same split to the monthly target-only branch (`selectedDaysAMonth` empty).
- [x] 2.3 Confirm habits with `selectedDaysAWeek`/`selectedDaysAMonth` set, and daily/custom-interval habits, are untouched by this change (no new branches added for them).

## 3. Preserve credit for completed non-critical days

- [x] 3.1 In `assignStreaks`, change the `if (!_appearsOnDay(habit, normalizedDay)) { continue; }` guard to also check the resolved day habit's progress (`|| dayHabit.hasAnyProgress()`), mirroring the existing widening pattern in `_filteredHabitsForDay`. Implemented via a new `progressHabit` parameter on `_appearsOnDay` (defaults to `habit`, which is already the correct per-day snapshot everywhere except this loop) so the weekly/monthly critical-day check for past days uses the day-specific counter instead of the live habit's current-period-only counter.
- [x] 3.2 Apply the equivalent fix in `recalculateLongestStreaks`.
- [x] 3.3 Verify `_filteredHabitsForDay` (already has the `|| habit.hasAnyProgress()` widening) needs no change, and confirm `habitsCountingForDay`/`classifyDayStatus` (stats_provider.dart) and `getThisWeekProgress`/`last_week_progress.dart` pick up the fix automatically through it. Confirmed: both route through `getHabitsFromDay`/`day.habits`, which already pass the frozen per-day habit clone into `_appearsOnDay`, so `progressHabit` defaults correctly with no further changes needed.

## 4. Tests

- [x] 4.1 Add unit tests (`test/providers/streak_logic_test.dart` or a new file alongside it) covering: non-critical zero-progress day is excluded from due-set; critical day with zero progress is a miss; critical day completed counts; non-critical day completed early is credited and shrinks the later critical window; today is always due while target unmet regardless of criticality. Added `test/providers/goal_habit_scheduling_test.dart`, including two `assignStreaks` end-to-end tests seeding real `Day` snapshots.
- [x] 4.2 Add an equivalent set of monthly-period test cases mirroring the weekly ones (different period-length math, same rule). Uses a fixed historical month (Jan 2019) for deterministic day-of-month math.
- [x] 4.3 Add/extend a `perfectDaysStreak`/`classifyDayStatus` test confirming a day isn't downgraded by a non-critical, unmet target-only habit, and is downgraded when a critical one is missed.
- [x] 4.4 Run `flutter test` and confirm no regressions in existing streak/stats tests. Full suite: 4 pre-existing failures in `habit_strength_insight_text_service_test.dart`/`habit_notification_text_builder_test.dart` (unrelated localization/variant-text assertions), confirmed present on `main` before this change via `git stash`. All streak/stats/scheduling tests pass, including the 12 new tests.

## 5. Manual verification

- [x] 5.1 Create a weekly target-only habit (e.g. 3x/week) with no specific days, let 1-2 early days pass with zero progress, and confirm the habit's streak/perfectDaysStreak are unaffected while the days remain non-critical. Verified by user in the running app.
- [x] 5.2 Confirm the habit still appears in today's list and can be completed on a non-critical day. Verified by user in the running app.
- [x] 5.3 Let the habit reach a critical day without completion and confirm it registers as a miss. Verified by user in the running app.
- [x] 5.4 Complete the habit early in a period and confirm the critical window shrinks accordingly (fewer forced days at the end). Verified by user in the running app.
- [x] 5.5 Repeat 5.1–5.4 for a monthly target-only habit. Verified by user in the running app.
- [x] 5.6 Check `last_week_progress.dart`'s day progress bars reflect the fix (a non-critical, unmet day isn't dragged down by this habit). Verified by user in the running app.
