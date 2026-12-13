## Why

When a user stops opening Habitt for weeks and comes back, the app currently says nothing. They land on the home screen and discover the damage by scrolling — broken streaks, a reset perfect-days counter, nothing acknowledging that they were gone. That silent discovery is the moment people delete habit trackers, and it arrives at exactly the point where the user is most fragile and most likely to churn.

The returning user also usually stopped *because* they were overcommitted. Someone who abandoned eight habits for three weeks will abandon them again if all eight are waiting on day one. The return is the only natural moment to offer them a smaller, achievable restart — asking on an ordinary day would be intrusive.

## What Changes

- **New welcome-back page**, shown once when the gap between `lastOpenedDate` and today is **≥ 7 days** (tunable const). It is pushed over the home page as a non-opaque route so it covers the reset state before the user can see it.
- **Animated intro**: grain texture over a `#94BCEB` → `#7CE4BB` gradient that dissolves into the normal `cp.bg` page while the "Welcome Back" title animates into its resting position. Not skippable by tap. The exit is the same animation in reverse — the overlay re-covers, the route pops, and the home page is revealed already built underneath.
- **Honest framing.** Streaks reset. The page does **not** offer to preserve them. It states the one number that stings (time away) and surrounds it with what survived: the longest perfect-days streak and the longest streaks of the habits the user was peaking on when they stopped. We explicitly rejected a "treat my absence as a pause" option — it rewards the exact behavior the app exists to prevent, and can be gamed by staying away longer. Habit strength is **not** claimed as preserved: it is a recency-weighted metric, and a returning user genuinely has no recent evidence, exactly like a new habit.
- **Optional narrowing.** A secondary "Pick a few to focus on" action (shown only when the user has more than 4 non-deleted habits) opens a sheet where the user selects the habits they are confident they can complete daily. Nothing is selected by default and the confirm button stays disabled until at least one is picked, so there is no path to pausing everything by inertia. Unselected habits are **paused** using the existing `isPaused` mechanic, and the user is told they can unpause from the Habits page.
- **"Start again"** remains the primary action: one tap, everything resumes as it was.
- **Batch pause API** on `HabitProvider` so pausing six habits notifies listeners once instead of rebuilding the widget tree six times mid-animation.
- **Paused habits become visually identifiable** on `HabitCard`, reusing the existing top-right slot that already renders a "Deleted / 2 days ago" block. Bulk-pausing is only safe if the user can see and reverse it afterwards.
- **Suppression rules**: never shown after a backup restore (which manufactures an artificial multi-month gap on what is effectively a fresh install), never shown twice for the same absence, and skipped entirely when the user has no active habits.

## Capabilities

### New Capabilities
- `welcome-back-page`: Detecting a qualifying absence, suppressing false positives, capturing pre-reset stats, and presenting the animated welcome-back page with its two actions.
- `welcome-back-habit-narrowing`: The focus-selection sheet, its selection rules, and the batch pause of unselected habits.
- `paused-habit-card-indicator`: Visual identification of paused habits in the all-habits list.

### Modified Capabilities
<!-- No existing spec's requirements change. `habit-strength-insights` is a dependency of this change's messaging but is modified by the separate absence-aware-stats change, not by this one. -->

## Impact

**The premise is already satisfied — no backfill dependency.** An earlier version of this proposal claimed absence does not break streaks and made day backfill a hard dependency. That was wrong. `HabitProvider`'s constructor calls `init()`, which runs `_loadMissingDays()`, materializing every missing day from `dateJoined` to today. Absence already breaks both the per-habit and perfect-days streaks, verified in [`test/providers/absence_backfill_behaviour_test.dart`](../../../test/providers/absence_backfill_behaviour_test.dart). So a returning user's streak genuinely has reset, and this page has something real to acknowledge.

**Depends on [`fix-historical-day-fidelity`](../fix-historical-day-fidelity/proposal.md).** This is the only hard dependency. Without it, the narrowing flow's bulk pause retroactively erases the misses those habits accrued during the absence and revives the streaks this page has just reported as broken.

**Absence-aware stats (3a) has been dropped entirely.** It was checked against the actual stats surface and found unnecessary: `completionRateLastWeek` is windowed to seven days so absence ages out, `habitsCompleted` counts completions and cannot be lowered by a miss, and there is no lifetime completion rate anywhere in the app. Habit strength decays and recovers, which is why this page does not claim it was preserved.

**Affected code:**
- `lib/util/update_last_date.dart` — absence detection; stats must be captured before `assignStreaks()` / `refreshPerfectStreak()` run
- `lib/providers/habit_provider.dart` — new batch `pauseHabits` path alongside the existing single `pauseHabit`
- `lib/widgets/habit_widget/habit_card.dart` — paused indicator
- New page + widgets under `lib/pages/` and `lib/widgets/`
- `lib/providers/backup_provider.dart` — restore must mark the gap as explained so the page is suppressed

**Reads (no change required):** `Habit.longestStreak` and `StatsProvider.longestPerfectDaysStreak`, both of which survive the reset by construction.

**Other:** one tiled noise PNG asset; new keys appended to the bottom of all five ARB files (`en`, `bs`, `de`, `es`, `it`). Mobile only — no shader dependency.
