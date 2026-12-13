## Why

Weekly/monthly habits with a target count but no specific days selected (e.g. "3 times a week") currently appear as due on every day of the period until the target is met. If the user doesn't complete it on the first few days, those days are recorded as misses even though the target is still fully achievable later in the period — this incorrectly breaks the habit's own streak and the app-wide perfectDaysStreak.

## What Changes

- Introduce a "critical day" concept for weekly/monthly habits scheduled by target count only (no `selectedDaysAWeek`/`selectedDaysAMonth`): a day is critical when the remaining days in the period equal (or are fewer than) what's still owed to hit the target — i.e. skipping it would make the target impossible.
- Today's live behavior is unchanged: the habit still appears in the current day's list and can be completed anytime while the target isn't yet met, so early completion is always possible.
- Once a day is no longer "today" (finalized), it only counts toward streak, perfectDaysStreak, and the day-progress calculation if it was **critical** or if it actually had progress (completed or partial). A non-critical day with zero progress is excluded entirely — no miss recorded, consistent with the app's existing "progress on a non-due day still counts" behavior (`hasAnyProgress()` widening).
- A critical day always counts, completed or not — this preserves real accountability at the end of the period.
- Apply identical logic to monthly target-only habits (same formula, month-length period).
- Mirror the existing `_appearsOnDay(...) || habit.hasAnyProgress()` widening pattern at the two direct-call sites in habit streak recomputation (`assignStreaks`, `recalculateLongestStreaks`) that currently call `_appearsOnDay` without that widening, so a completed non-critical day isn't incorrectly dropped from the streak.

## Capabilities

### New Capabilities
- `goal-habit-scheduling`: Determines when a weekly/monthly target-only habit (no specific days selected) is due for streak/perfectDaysStreak/progress-bar purposes, using a dynamic "critical day" window derived from remaining target vs. remaining days in the period, while keeping live/today visibility unchanged.

### Modified Capabilities
<!-- None. No existing spec's requirements change. -->

## Impact

- **Touched code:** `lib/providers/habit_provider.dart` — `_appearsOnDay` (weekly/monthly target-only branches), `assignStreaks`, `recalculateLongestStreaks`. No new Hive fields; the critical-day check is derived on the fly from existing `weeklyTarget`/`monthlyTarget`, `_effectiveTimesCompletedThisWeek`/`_effectiveTimesCompletedThisMonth`, and the day's date.
- **Downstream, unchanged code that benefits automatically:** `lib/providers/stats_provider.dart` (`classifyDayStatus`/perfectDaysStreak) and `lib/widgets/main_page/last_week_progress.dart` (day progress bars) both read through `_filteredHabitsForDay`/`habitsCountingForDay`, so they pick up the fix without direct modification.
- **No impact:** habits with explicit `selectedDaysAWeek`/`selectedDaysAMonth`, daily/custom-interval habits, backup/sync, and notification scheduling (today's live due-check is unchanged, so reminders keep firing every day the target isn't yet met).
