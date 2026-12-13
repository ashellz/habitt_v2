## Why

The two streak engines disagree about what partial progress means. The perfect-days engine treats a partial day as neutral — it prevents the day from breaking the run, but does not reset miss tolerance. The per-habit engine treats the same day as a full reset, wiping the consecutive-miss counter back to zero.

The practical effect is that a per-habit streak can survive indefinitely on a `miss, partial, miss, partial` rhythm that never once completes the habit. That is not a streak, and the perfect-days engine already agrees it is not.

The divergence also makes the rule unteachable. The `streak-health-state` change ships copy that explains tolerance to users, and that copy can only be honest about one of the two rules.

## What Changes

- **BREAKING (user-visible):** Partial progress on a habit becomes neutral for that habit's streak — it no longer resets the consecutive-miss counter. A habit whose history alternates misses and partial progress will now break where it previously survived.
- The tail-miss freeze introduced by `streak-health-state` moves with the reset condition: partial progress stops settling the tail, since it no longer resets tolerance.
- Both per-habit walks (`assignStreaks` and `recalculateLongestStreaks`) read `kStreakMissTolerance` instead of a hardcoded `3`, so all three walks in the codebase share one constant.
- No epoch guard, no grandfathering. `assignStreaks` recomputes from full history on every app open, so there is no point at which an old value could be preserved.

## Capabilities

### New Capabilities
- `streak-miss-tolerance`: The rule governing how consecutive misses break a streak, and how each day classification (complete, partial, unscheduled, miss) affects the tolerance budget. Applies to both the perfect-days streak and per-habit streaks, which this change brings into agreement. The rule currently exists only in code.

### Modified Capabilities
- `streak-health-state`: The "Per-habit consecutive-miss count is retained" requirement states that partial progress resets per-habit tolerance and that unification is deferred. Both statements stop being true.

## Impact

**Code** — `lib/providers/habit_provider.dart` only. Two loops, `assignStreaks` (~line 1642) and `recalculateLongestStreaks` (~line 1515), each in their partial-progress branch and their hardcoded `>= 3` check.

**Not touched** — the perfect-days engine (already correct), Hive models and adapters, backup and sync payload shapes, the widgets, and all copy.

**Who is affected**

Only habits with a tracking type can log partial progress, so boolean habits are entirely unaffected. Within amount- and duration-tracked habits, only histories that interleave partial progress with misses change outcome. A history of pure completions, pure misses, or completions with isolated misses computes identically before and after.

**What users see**

- `habit.streak` can drop on the next app open, since `assignStreaks` runs on cold start and day rollover.
- `habit.longestStreak` can drop, but only through a backup restore — `recalculateLongestStreaks` is called from restore paths only, and `updateStreak` raises longest without ever lowering it. That write updates the field's sync timestamp, so a lowered record propagates to the user's other devices rather than being recoverable from them.

There is no mitigation for either, which is the accepted cost of the change rather than an oversight: any streak lost was being propped up by days the user never completed the habit.
