## Context

`LastWeekProgress` (`lib/widgets/main_page/last_week_progress.dart`) renders a horizontally scrolling strip of day pills. Every pill routes taps through the same code path — `onPressed: () => context.read<HabitProvider>().setSelectedDate(date)` — for any selectable day (past, back to `dateJoined`, or today; future days are disabled). A second entry point, the expanded month calendar (`main_pages/main_page.dart:169`), calls the same `HabitProvider.setSelectedDate`. Tapping a past pill silently switches the "Today" section below to show/edit that day's habits — there's no visual cue that this is possible.

The strip's rest scroll position is index 0 (rightmost, newest). `_futureFillDays = (7 - today.weekday).clamp(0, 6)` pads the strip with upcoming days so a visual "week" is always filled. On every weekday except Monday, this leaves at least one past day (yesterday) visible in the initial 7-pill viewport. On Monday, `futureFillDays == 6`, so today plus six future days exactly fill all 7 slots and yesterday is scrolled fully off-screen at rest.

## Goals / Non-Goals

**Goals:**
- Make the "you can tap a previous day" capability discoverable via a one-time, low-friction visual hint.
- Guarantee the hint is actually visible at rest on every weekday, including Monday.
- Dismiss permanently and automatically the first time the user demonstrates they've learned the behavior (selects any non-today date, via either entry point).

**Non-Goals:**
- No completeness-based conditional logic (e.g. "only show if yesterday wasn't fully completed"). Always show on yesterday when the base conditions hold.
- No arrow-button-next-to-"Today" affordance (rejected in favor of the dot; it implies pagination, not per-day tappability).
- No re-triggering of the hint after dismissal, and no per-day-of-week or repeat-showing logic — one flag, one lifetime.

## Decisions

**Dismissal chokepoint: `HabitProvider.setSelectedDate`, not the widget's `onPressed`.**
`setSelectedDate` is the single method both the day strip and the month calendar call to change the selected date. Marking the hint discovered there (guarded by `!isSameDay(date, today)`) covers both UI paths with one line of logic, instead of duplicating a "mark discovered" call in two separate widgets that could drift out of sync.

**Persistence: new key in `PreferencesProvider`, not `HabitProvider`.**
`PreferencesProvider` already owns exactly this shape of flag (`_kShowStreakCelebrationKey`, `_kShowCategoriesOnMainPageKey`, etc. — private `SharedPreferences`-backed bool, getter, setter that persists + calls `notifyListeners()`). `HabitProvider` owns habit/day data, not UI-onboarding state, so the new flag belongs alongside its siblings in `PreferencesProvider`. `setSelectedDate` will call into `PreferencesProvider` to flip it — this does mean `HabitProvider` needs read access to `PreferencesProvider` at the call site (via `context` where `setSelectedDate` is invoked, or the flag-flip is done by the two callers instead of inside `setSelectedDate` itself if `HabitProvider` has no dependency on `PreferencesProvider`). Given `HabitProvider` does not currently depend on `PreferencesProvider` (see provider dependency order in CLAUDE.md), the discovery check should live in the two call sites (`last_week_progress.dart`, `main_page.dart`) immediately before/after invoking `setSelectedDate`, both reading `PreferencesProvider` from `context`, rather than inside `HabitProvider` itself. This keeps `HabitProvider` free of a new cross-provider dependency while still centralizing the *condition* (non-today date) as a shared one-line check.

**Color: `cp.error`, not `cp.fail`.**
`cp.fail` already carries "this day's progress was low" meaning within this exact widget (see `progressColor()`). Reusing it for an unrelated "look here" hint would make the dot look like a progress warning. `cp.error` is unused in this widget and is otherwise established in `ColorProvider` as a distinct attention/alert token.

**Visual placement: mirror the existing streak-badge overlay pattern.**
The app already has a small circular badge overlaid on a card's top-right corner (the streak flame count on habit tiles). Reusing that positioning convention (`Positioned` over a `Stack`, offset outside/at the corner of the pill) keeps the new element visually consistent rather than inventing a new badge language.

**Monday scroll adjustment: computed generically, not weekday-hardcoded.**
Rather than special-casing `if (today.weekday == DateTime.monday)`, the initial-scroll logic checks whether yesterday's pill index falls outside the default at-rest visible range and, if so, shifts the scroll offset left by exactly one day-increment (`_dayWidth + spacing`). This derives correctness from the same `_futureFillDays` math that causes the problem, rather than duplicating weekday-specific knowledge in a second place — if the fill-day formula ever changes, the visibility check still holds.

**Side effect of the scroll shift is accepted, not suppressed.**
Shifting the rest offset away from 0 will naturally flip `_isAtRightEdge` to false, which already drives the existing right-edge fade/arrow hint ("more content to the right, tap to return to today"). This is a pre-existing affordance firing correctly under a new condition, not a new UI element to build or a bug to guard against.

## Risks / Trade-offs

- **[Risk]** The one-time scroll adjustment on Monday changes the strip's default rest position away from "today pinned rightmost," which the existing `progress-strip-backfill` spec guarantees. → **Mitigation**: scope the exception narrowly (only when hint conditions are met) and update that spec's delta explicitly rather than silently violating it; once the hint is dismissed, the strip reverts to opening at true rest (offset 0) on all days including Monday.
- **[Risk]** Users who joined very recently (yesterday is before `dateJoined`) never see the hint at all. → **Mitigation**: accepted — for those users there's no valid previous day to demonstrate the feature on; the hint will become eligible the day after their first full tracked day.
- **[Risk]** Because the flag defaults to "not discovered" for all existing users, everyone sees the dot once on their next app open post-update, including long-time users who already know the feature. → **Mitigation**: accepted per product decision (target all users); the hint is a single low-friction dot, not a blocking dialog, so the cost of showing it to someone who already knows is minimal.

## Migration Plan

No data migration required. The new `SharedPreferences` key is absent for all installs (new and existing) until this change ships, and its getter defaults to `false` (not discovered), so the hint activates for every user on first launch after update. No rollback concerns beyond a standard revert (removing the dot rendering and the `setSelectedDate`-adjacent flag write); the persisted key itself is harmless if left orphaned in `SharedPreferences` after a rollback.
