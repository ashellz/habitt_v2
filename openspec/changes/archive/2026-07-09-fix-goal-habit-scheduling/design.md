## Context

`lib/providers/habit_provider.dart` has a single function, `_appearsOnDay` (private, exposed as `appearsOnDay`), that decides four different things at once for every habit/day pair: whether it shows in the day's habit list, whether a notification fires, whether it counts toward `Habit.streak`/`longestStreak`, and (via `habitsCountingForDay` → `stats_provider.dart`'s `classifyDayStatus`) whether it counts toward `perfectDaysStreak` and the day-progress fraction shown in `lib/widgets/main_page/last_week_progress.dart`.

For weekly/monthly habits with a target count but no specific days (`selectedDaysAWeek`/`selectedDaysAMonth` empty), the current rule is simply `completedSoFar < target`, re-evaluated per day with no awareness of how many days remain in the period. This means the first few days of a period can be marked "due," then recorded as misses, even though the target is still fully achievable — incorrectly breaking both the habit's own streak and the app-wide perfectDaysStreak.

A widening already exists at the UI/stats aggregation layer: `_filteredHabitsForDay` includes a habit on a day if `_appearsOnDay(habit, day) || habit.hasAnyProgress()`. This means a habit that got progress on a day it wasn't strictly "due" already gets included and credited — this pattern is reused, not reinvented, by this change.

## Goals / Non-Goals

**Goals:**
- Stop early, non-critical days of a weekly/monthly target-only period from being recorded as misses when the target is still achievable.
- Preserve a real deadline: once skipping a day would make the target mathematically impossible, that day must still count (and can still be a genuine miss).
- Keep today's live behavior unchanged — the habit still appears in today's list and can be completed any day the target isn't yet met, including on the very first day of the period.
- Apply one identical rule to both weekly and monthly target-only habits.
- Make the fix retroactive with no data migration: since `classifyDayStatus`/`assignStreaks`/`recalculateLongestStreaks` recompute live from stored `Day` snapshots, previously mis-recorded misses self-correct the next time streaks/stats recompute.

**Non-Goals:**
- No change to habits that have explicit `selectedDaysAWeek`/`selectedDaysAMonth` set — those already have real due-dates and are unaffected.
- No change to daily or custom-interval habits.
- No new persisted fields (no `periodStart`/`periodEnd`/`targetMetForPeriod` on `Habit` or `Day`) — the critical-day check is derived on the fly from existing fields.
- No change to notification timing — reminders keep firing every day the target isn't met, matching current behavior.
- The "reveal non-due habits for manual logging" idea discussed alongside this is explicitly out of scope; it is a separate, later proposal.

## Decisions

**Decision: A day is "critical" when `owed >= daysLeftInPeriod`.**
`owed = target - effectiveCompletedSoFar(habit, day)` (reusing `_effectiveTimesCompletedThisWeek`/`_effectiveTimesCompletedThisMonth`, already in the file). `daysLeftInPeriod` is `8 - date.weekday` for weekly (weeks are Monday-start per the existing `_weekKey` helper) and `daysInMonth(date.year, date.month) - date.day + 1` for monthly. This is a pure function of existing data — no new fields, no stored period boundaries. Completing early lowers `owed`, which pushes the critical window later or shrinks it, entirely as a side effect of the formula (e.g. completing once mid-week turns "last 3 days critical" into "last 2 days critical" automatically).
- *Alternative considered:* fixed window of exactly the last `target` days of the period, independent of early progress. Rejected — doesn't reward completing early with a smaller remaining window, and was explicitly the earlier, less flexible version of the same idea.
- *Alternative considered:* fully forgiving model where a skipped period never counts as a miss anywhere. Rejected per product decision — a target habit needs a real deadline at the end of the period, not just best-effort tracking.

**Decision: `_appearsOnDay`'s weekly/monthly target-only branches apply the live `completedSoFar < target` check only for today; for any other day they return true only if that day was critical.**
This preserves current live/today behavior exactly (habit shows all day, every day, until the target is met) while changing only how *past, finalized* days are judged. Combined with the existing `hasAnyProgress()` widening at the call sites that already have it, a past non-critical day is included if and only if it was critical OR had actual progress — a non-critical, zero-progress day is simply absent from the day's counted-habit set, not present-and-missed.
- *Alternative considered:* compute criticality once and store it on the `Day` snapshot at save time. Rejected — adds a persisted field and a migration path for existing data for no benefit; the formula is cheap to recompute from existing fields on every read, and recomputation is what makes the fix retroactive for free.

**Decision: Mirror the `hasAnyProgress()` OR-widening at the two direct `_appearsOnDay` call sites in `assignStreaks` and `recalculateLongestStreaks`.**
These two call sites gate entry into the completed/miss branch on `_appearsOnDay` alone, without going through `_filteredHabitsForDay`'s widening. Left as-is, a completed non-critical day (e.g. finishing on Monday when the deadline isn't until Friday) would be skipped entirely by `_appearsOnDay` returning false, losing its `streak++` credit. Both sites already resolve the day's habit clone (`dayHabit`) for the completion check, so the fix is `_appearsOnDay(habit, day) || dayHabit.hasAnyProgress()` — the same expression already used elsewhere, not a new concept.
- *Alternative considered:* change `_appearsOnDay`'s signature to accept the day's progress state directly and fold the widening inside it. Rejected — `_appearsOnDay` is called in places (e.g. notification scheduling) where only the live/current habit is available, not a specific day's frozen progress; keeping the widening at the call site is more local and doesn't touch unrelated callers.

**Decision: Identical formula for monthly, only the period-length function differs.**
No monthly-specific behavior was requested; using the same `owed >= daysLeft` check with `daysInMonth` instead of the week-length constant keeps the mental model single and avoids a second rule to maintain or explain.

## Risks / Trade-offs

- **A completely skipped period still registers a miss on its critical days** (by design) → this is the intended deadline; flagged explicitly since it was the crux of the earlier "how forgiving should this be" discussion.
- **Retroactive self-correction on existing installs** — users with habits already mid-period when this ships will have their remaining days re-evaluated under the new rule immediately (streak recompute is lazy/on-read), which could unexpectedly *raise* a previously-broken streak the next time it's viewed. This is the desired outcome (bug fix), but should be called out in release notes since streak numbers may jump.
- **Week-start assumption** — the critical-day math for weekly habits relies on the existing Monday-start `_weekKey` definition; if that assumption ever changes (e.g. a future "week starts on Sunday" preference), the `daysLeftInPeriod` formula must be updated alongside it.
- **`_appearsOnDay` is also used for notification scheduling** — confirmed unaffected here since notifications key off the live/today branch, which is unchanged, but any future caller relying on `_appearsOnDay` for a *past* day should be checked against the new "critical or progress" semantics rather than assuming "due" means "on the schedule."

## Migration Plan

No data migration required — this is a pure computation-logic change over existing fields. Deploy as a normal app update. No rollback concerns beyond reverting the code change; no stored data is written in a new shape.

## Open Questions

None outstanding — the forgiving-until-critical model, today-always-visible behavior, and identical weekly/monthly treatment were all confirmed in discussion before this proposal was written.
