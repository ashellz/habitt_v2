## Why

Users have no way to know when missing a day actually matters. Streaks tolerate two consecutive misses before breaking, but that tolerance is invisible — the streak widget looks identical whether the user has full slack or is one miss away from losing a 40-day run. People lose streaks they would have saved, simply because nothing told them today was the day that counted.

## What Changes

- Expose the consecutive-miss counter that both streak engines already compute internally and currently discard.
- Derive a **streak health state** from that counter combined with today's live completion status, so the state reflects what the user has done *today* rather than being frozen at midnight.
- `NewPerfectDaysStreak` renders three visual states — healthy, fading, critical — using the new `streak-fade.svg`, `ice-over.svg`, and `ice-left.svg` assets. It continues to hide entirely when the streak is zero.
- Supporting copy changes with the state, and splits further by today's progress so the message softens the moment the user logs something. This teaches the tolerance rule at the point where it is useful, without a separate explainer.
- `StreakBadge` reflects the same three states through its icon only. No copy, no layout change.
- The perfect-days widget gains the optimistic `+1` that `StreakBadge` already applies, so the number moves the moment today becomes perfect — guarded by `streak > 0` to match badge behaviour.
- Remove the orphaned `showStreakBadge` localization key (present in all locale files, wired to nothing).

No Hive schema change, no persisted field, no data migration. Every value is derived from data already in the box.

## Capabilities

### New Capabilities
- `streak-health-state`: Derivation of a streak's health (healthy / fading / critical) from consecutive misses and today's live completion status, and its presentation on the perfect-days streak widget and per-habit streak badges.

### Modified Capabilities
- `streak-badge-entry-animation`: One scenario references a `showStreakBadge` preference that does not exist in code. Corrected as part of removing the orphaned key.

## Impact

**Code**
- `lib/providers/stats_provider.dart` — `computeCurrentStreak` returns streak plus tail-miss count; cached alongside `_perfectDaysStreak`.
- `lib/providers/habit_provider.dart` — `assignStreaks` retains its per-habit `consecutiveMisses` in an in-memory map instead of discarding it.
- `lib/widgets/main_page/new_perfect_days_streak.dart` — three visual states, state-aware copy, optimistic `+1`.
- `lib/widgets/main_page/habits/habit_widget/streak_badge.dart` — icon state.
- `lib/util/streak_praise.dart` — additional copy pools per state.
- `lib/l10n/*.arb` + generated localizations — new keys, orphaned key removed.

**Assets** — `assets/images/new-svg/{streak-fade,ice-over,ice-left}.svg` (already in the repo, currently unused).

**Not touched** — Hive models and adapters, backup/sync, notifications, `StreakCalendar`, habit details page.

**Explicitly deferred to later changes**
- Unifying per-habit partial-progress semantics with the perfect-days rule (changes persisted `habit.streak` / `habit.longestStreak`, retroactive).
- Backfilling day records for periods when the app was not opened.
- Streak-risk notifications.

Until the backfill change lands, the fading and critical states under-trigger: they only reach users who open the app and do not complete, not users who are absent. The states shown are correct for everyone who sees them; there are simply fewer of them than there will be later.
