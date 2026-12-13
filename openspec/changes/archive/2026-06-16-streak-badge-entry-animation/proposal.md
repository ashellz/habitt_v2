## Why

The streak badge appears instantly when today is selected, which feels abrupt — especially on cold start when every badge pops in at once. A staggered entrance animation gives the UI a sense of life and communicates the ordered structure of the habit list without adding noise to day-to-day interactions.

## What Changes

- `HabitProvider` gains a `streakEntryEpoch` counter that increments on two events: cold start (after habits load) and when the user selects today via the week progress bar.
- `HabitProvider` gains a `streakExitEpoch` counter that increments when the user switches away from today to any non-today date.
- `NewHabitWidget` animates its `StreakBadge` in with a fade + upward float on each entry epoch change, with a per-habit delay of `globalIndex × 100ms`.
- `NewHabitWidget` animates its `StreakBadge` out with a simultaneous 300ms fade (no slide, no stagger) on each exit epoch change. The badge stays in the widget tree during the fade before being removed.
- Animation only triggers on meaningful transitions — not on every widget rebuild or hot reload.

## Capabilities

### New Capabilities

- `streak-badge-entry-animation`: Staggered fade-in + float-up entrance for `StreakBadge` widgets, triggered on cold start and on returning to today from a past date. Simultaneous fade-out when leaving today for any non-today date.

### Modified Capabilities

<!-- None — no existing spec-level behavior changes. -->

## Impact

- `lib/providers/habit_provider.dart` — adds `streakEntryEpoch` and `streakExitEpoch` fields; increments entry epoch in `init()` and `setSelectedDate()` (today destination); increments exit epoch in `setSelectedDate()` (non-today destination when origin was today).
- `lib/widgets/main_page/habits/habit_widget/new_habit_widget.dart` — adds third `AnimationController` (`_streakExitController`) for exit fade, `_animatingOut` flag, `_lastExitEpoch` tracker, exit epoch detection in `build()`, status listener for cleanup, updated render guard (`isToday || _animatingOut`).
- No API changes, no new dependencies, no breaking changes.
