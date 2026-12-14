## Context

Absence handling today lives entirely in `updateLastOpenedDate` ([lib/util/update_last_date.dart](../../../lib/util/update_last_date.dart)), called from `HomePage.initState`'s post-frame callback and again on every `AppLifecycleState.resumed` ([lib/pages/home_page.dart:64](../../../lib/pages/home_page.dart:64), [:132](../../../lib/pages/home_page.dart:132)). It compares `lastOpenedDate` against today and, on any day change, snapshots the last day, resets completion, resets schedule counters, reassigns streaks, and refreshes the perfect-days streak. It does the same work for a one-day gap as for a one-year gap, and tells the user nothing.

The pieces this change needs mostly exist already:

- `Habit.isPaused` is a first-class synced field with LWW timestamps ([lib/models/habit.dart:59](../../../lib/models/habit.dart:59)); `HabitProvider.pauseHabit` already cancels notifications and refreshes today's habits ([lib/providers/habit_provider.dart:1061](../../../lib/providers/habit_provider.dart:1061)); paused habits are filtered out of every day query via `_appearsOnDay`.
- `Habit.longestStreak` is synced, and `StatsProvider.longestPerfectDaysStreak` is persisted in `SharedPreferences` ([lib/providers/stats_provider.dart:185](../../../lib/providers/stats_provider.dart:185)). Both survive the rollover reset without any extra capture step.
- `HabitCard` already has a state-label branch that swaps the reorder handle for a two-line "Deleted / 2 days ago" block ([lib/widgets/habit_widget/habit_card.dart:76](../../../lib/widgets/habit_widget/habit_card.dart:76)).
- `maybeShowStreakCelebration` establishes the precedent for a post-launch modal driven from the home page's lifecycle hooks.

So this change is mostly presentation plus one sequencing fix, not new infrastructure.

**A premise this design once rested on turned out to be false.** An earlier version held that absence does not break streaks, and treated day backfill as a hard dependency. It does break them: `HabitProvider`'s constructor calls `init()`, which runs `_loadMissingDays()` and materializes every missing day from `dateJoined` to today. This is verified in [`test/providers/absence_backfill_behaviour_test.dart`](../../../test/providers/absence_backfill_behaviour_test.dart) — a real ten-day gap is filled and both streaks fall to zero. The page's premise holds as-is, with no backfill and no epoch.

## Goals / Non-Goals

**Goals:**

- Present a returning user with an acknowledgement of their absence before they can discover the damage themselves.
- Show the record that survived — longest perfect-days streak and longest habit streaks — rather than an inventory of losses.
- Offer, but never force, a narrowing of active habits at the one moment when asking is not intrusive.
- Make paused habits visible and reversible in the all-habits list, which is the precondition that makes bulk pausing safe.
- Leave the existing rollover behaviour byte-for-byte identical for gaps under the threshold.

**Non-Goals:**

- Any change to streak accounting. Streaks reset honestly; no restore, freeze, or retroactive-pause option is introduced. This was decided and rejected explicitly — see Decisions.
- Historical day fidelity, specified and implemented in [`fix-historical-day-fidelity`](../fix-historical-day-fidelity/proposal.md). This change depends on it, because narrowing would otherwise trigger the defect it fixes.
- Absence-aware habit strength and stats, once tracked as change **3a** and now dropped entirely. Habit strength is deliberately allowed to decay across an absence: it is recency-weighted, zero correctly represents "no recent evidence," it is the same starting point a new habit has, and it recovers within a couple of weeks. No other stat needs protecting — `completionRateLastWeek` is windowed to seven days and `habitsCompleted` counts completions only.
- Freeze tokens or any short-lapse (1–3 day) protection mechanic. A different feature for a different problem.
- Frozen *days* as a calendar state. Only frozen habits exist and that stays true.
- Web and desktop treatment. This ships mobile-only.

## Decisions

### Split detection from application

`updateLastOpenedDate` currently detects and mutates in one pass. It gets split into three phases: **detect** the gap and evaluate suppression, **present** the welcome-back route, then **apply** the existing rollover work underneath the presented page.

*Why:* the page must cover the home page before the user perceives anything, and the rollover must not have zeroed the numbers the page wants to display. Splitting also means the intro animation and the rollover work overlap rather than serialise.

*Alternative considered:* leave `updateLastOpenedDate` intact and read stats afterwards. Rejected — it depends on `longestStreak` and `longestPerfectDaysStreak` never being touched by any future rollover change, which is a silent-breakage trap. Explicit capture is cheap.

### Present as a non-opaque route over the home page

The page is pushed with a `PageRouteBuilder` that is non-opaque and has no route transition of its own. Every animation lives inside the page's widget tree.

*Why:* the exit requirement — cover the screen, then reveal a home page that is already built — falls out for free. The overlay animates to full cover, then `pop()` reveals what was always underneath.

*Alternative considered:* replacing the route and cross-fading between two pages. Rejected: it requires coordinating an animation across a route boundary, and it rebuilds the home page on the way back, which is both slower and visibly different from the "reveal" the design calls for.

*Consequence to handle:* both call sites fire from post-frame callbacks, so the home page has already painted at least one frame. Because the rollover has not yet run at that point, the frame shows the user's *pre-absence* state rather than the reset state — the wrong thing to show, but not a spoiler. The page's background starts fully opaque to minimise it; this needs verification on a slow device.

### Grain as a pre-baked tiled PNG

The grain is a tiled noise texture with animated opacity, over a `#94BCEB` → `#7CE4BB` gradient animated via `Gradient.lerp`. The "Welcome Back" title moves with `AnimatedAlign` within the same tree — no `Hero`, since there is no route boundary to cross.

*Alternative considered:* a fragment shader. Rejected — mobile-only makes it viable, but a static texture produces an identical result with no Impeller-version risk and no shader compilation jank on first frame.

### Two-stage re-show marker

One marker records that an absence has been *surfaced* (written on entry) and a second that it was *dismissed* via a button. A relaunch during a surfaced-but-undismissed absence re-presents the page in its resting state with no intro animation, and still animates out on dismissal.

*Why:* writing a single marker on dismissal lets a kill during the animation replay the whole experience; writing a single marker on entry loses the page entirely for a user whose app crashed. Two flags cost one extra `SharedPreferences` key and handle both.

### Featured habits ranked by recency of their record

The preserved-record section features habits whose longest streak was set close to when the user stopped, rather than simply the largest numbers in the box. `Habit.timestamps['longestStreak']` records when that value last moved and is the natural ranking signal.

*Why:* a personal best of 45 set two years ago says less to a returning user than a best of 20 they were sitting on the week they stopped. The point of the section is "you were doing this well, recently," not "here is your all-time high."

*To verify during implementation:* the write to `timestamps['longestStreak']` that exists today is on the update-from-instance path ([lib/models/habit.dart:316](../../../lib/models/habit.dart:316)). If `assignStreaks` does not also stamp it, the timestamp only moves on sync and cannot be used as-is.

### Restore suppression via an explicit signal from the restore path

`BackupProvider`'s restore path marks the resulting gap as explained rather than the welcome-back detector trying to infer it.

*Why:* every inference heuristic here is wrong somewhere. "Gap longer than N months" punishes a genuinely long absence; "app installed recently" breaks for a same-device restore. The restore path knows for certain that it just manufactured the gap, so it should say so.

### Batch pause as a separate provider method

`pauseHabits(List<Habit>)` is added alongside `pauseHabit`, performing the per-habit model mutation and notification cancellation for each, then persisting and notifying once.

*Why:* the existing single-habit method notifies per call, so a six-habit selection triggers six full tree rebuilds during the dismissal animation. The existing method is left untouched so the details-page flow is unaffected.

### Paused indicator reuses the deleted-card slot

The paused indicator occupies the same top-right position as the existing deleted branch, with the same two-line label-over-relative-time treatment, sourcing its timestamp from `habit.timestamps['isPaused']`. The card's icon and title are additionally dimmed.

*Why:* it is the established pattern for exactly this kind of state, and the data is already there. The dimming matters because a corner label alone is easy to miss when scanning a grid of eight cards, and the whole safety argument for bulk pausing rests on the user being able to see what happened.

*Consequence:* the reorder handle is replaced on paused cards. `ReorderableWrap` drags from the card body rather than the handle, so reordering still works, but the affordance is less obvious for paused habits. Accepted.

## Risks / Trade-offs

**A returning user is shown a setup flow instead of their app** → The narrowing action is secondary and optional, gated to users with more than 4 habits, and "Start again" is a single tap. Nothing is selected by default and the confirm button is disabled until a selection exists, so there is no inertia path into a narrowed state.

**A user bulk-pauses habits and cannot find them again** → Paused habits already appear in the all-habits list ([lib/pages/main_pages/habits_page.dart:178](../../../lib/pages/main_pages/habits_page.dart:178) filters only `isDeleted`), and the paused indicator makes them identifiable. The confirmation copy names the Habits page explicitly. This is why the card indicator is in scope rather than deferred.

**Narrowing revives the streaks the page just reported as broken** → Bulk-pausing habits would erase the misses they accrued during the absence. Fixed by [`fix-historical-day-fidelity`](../fix-historical-day-fidelity/proposal.md), which this change must not be applied before.

**Home page flashes pre-absence state for a frame before the overlay covers it** → Overlay starts fully opaque; needs verification on a low-end device. If it proves visible, the fallback is a provider flag the home page checks to defer its first meaningful paint.

**`maybeShowStreakCelebration` fires on the same lifecycle callback and could stack with the welcome-back page** → Investigated and no guard is needed. It shows only when `streak >= 1 && streak > celebrated` ([lib/util/perfect_streak_celebration.dart:29](../../../lib/util/perfect_streak_celebration.dart:29)). A returning user's streak is zero once the absence is accounted for, so it never exceeds the celebrated value and the dialog does not fire.

**Resume-path presentation lands over a non-home tab** → Detection also runs on `AppLifecycleState.resumed`, but a 7-day gap cannot realistically be reached without a cold start, since the OS reclaims backgrounded apps long before that. If it does occur — a manual clock change, for instance — pushing over the current route still behaves correctly, because the non-opaque overlay reveals whatever was underneath on dismissal. No special handling.

**No tap-to-skip makes a repeated or slow animation feel trapping** → Mitigated by the two-stage marker (the intro plays once per absence, never on a re-present) and by honouring reduced-motion, which drops the animation entirely.

**Five ARB files drift** → New keys are appended to the bottom of every locale file in the same task, not deferred.

## Open Questions

- Exact copy for each locale, including the years-and-months duration format, which is not a simple pluralisation and may need per-locale phrasing rather than a shared template.
- How many habits to feature in the preserved-record section. The ranking signal is settled (recency of the longest-streak record); the count is not.
