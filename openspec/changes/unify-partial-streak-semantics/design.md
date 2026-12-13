## Context

Habitt computes streaks in two places that were written independently and never reconciled.

`computeCurrentStreak` in `lib/providers/stats_provider.dart` drives the perfect-days streak. A `perfect` day resets miss tolerance to `kStreakMissTolerance`; `partial` and `none` are neutral; a `miss` consumes tolerance and the run breaks once tolerance is exhausted.

`assignStreaks` in `lib/providers/habit_provider.dart` drives per-habit streaks. It uses the same tolerance of two, but written as a hardcoded `consecutiveMisses >= 3`, and it treats partial progress as a full reset:

```dart
if (dayHabit.tracksAmount && dayHabit.amountCompleted > 0) {
  consecutiveMisses = 0;
  continue;
}
```

`recalculateLongestStreaks` carries a second copy of the same logic, with the same hardcoded threshold and the same partial-resets branch.

The divergence produces a streak that never ends. A user who logs one sip of water on alternate days, never reaching the target, keeps the habit's streak alive forever:

```
history:  MISS  partial  MISS  partial  MISS  partial …
current:  cm=1   cm=0    cm=1   cm=0    cm=1   cm=0    → survives indefinitely
unified:  cm=1    —      cm=2    —      cm=3     —     → breaks on the third miss
```

The `streak-health-state` change made the divergence load-bearing rather than academic. It ships copy that teaches users how tolerance works, and it deliberately tied the per-habit tail-miss freeze to whatever currently resets tolerance — including partial progress — so the badge would never claim a risk the engine would not act on. That was a holding position pending this change.

## Goals / Non-Goals

**Goals:**

- One rule for what resets miss tolerance, applied identically by both engines.
- One constant for the tolerance value, read by all four walks.
- Capture the rule in a spec, since it currently exists only as four separate implementations.

**Non-Goals:**

- Changing the tolerance value itself. It stays at two.
- Touching the perfect-days engine, which already implements the target rule.
- Preserving existing streak values. See Decision 2.
- Reconciling the two engines' *other* differences, which are already equivalent in effect: an unscheduled per-habit day is skipped by a `continue` while the perfect-days engine classifies an empty day as `none`, and both are neutral. Partial progress is the only genuine divergence.

## Decisions

### 1. Adopt the perfect-days rule, not the per-habit rule

The unification could go either way. It goes toward the perfect-days rule because that rule is defensible and the other is not: a streak is a record of doing the thing, and partial progress is by definition not doing the thing. Treating it as a full reset lets a streak grow arbitrarily long without a single completion.

Partial progress keeps its one genuine privilege — it does not *break* a run — so a user who logs something still gets credit for showing up. What it stops doing is erasing the misses around it.

### 2. No epoch guard

An epoch-keyed split rule was considered: old semantics for days before the update, new semantics after. It was rejected in exploration and the reasoning is recorded here because the option will look attractive again the first time someone reports a lost streak.

The objection is not implementation cost. The split is about three lines inside each loop. The objection is that a single streak run would then be governed by two different break rules — permanently, in two call sites, for every future reader of this code. Every subsequent change to streak logic would have to reason about both.

The blast radius does not justify that. Compare it to the day-backfill change, which *does* warrant an epoch guard:

| | backfill | this change |
|---|---|---|
| Trigger | one long absence | miss/partial alternation |
| Requires | nothing | an amount- or duration-tracked habit |
| Damage | can erase a 100-day streak | shaves runs propped up by partial days |
| Guard | worth it | not worth it |

There is also a structural reason a guard would be awkward here: `assignStreaks` recomputes from full history on every app open. There is no moment at which an existing value is "current" and could be frozen. A guard would have to be baked into the walk itself rather than applied once at upgrade.

### 3. Accept that longest streak can drop, and only through restore

Two persisted values are at risk, and they behave differently.

`habit.streak` is rewritten by `updateStreak` on every `assignStreaks` pass, so it drops on the next cold start or day rollover for any affected habit.

`habit.longestStreak` is safer than it first appears. `updateStreak` raises it and never lowers it, so the ordinary path cannot touch a user's record. Only `recalculateLongestStreaks` calls `setLongestStreak`, which writes unconditionally — and that function is invoked exclusively from backup restore paths (`backup_provider.dart` twice, `backup_service.dart` once). So a user's longest streak survives this change until they restore a backup.

When it does drop, the write updates `timestamps['longestStreak']`, so the lowered value wins the sync merge and propagates to the user's other devices. It is not recoverable from a second device.

That is accepted rather than mitigated. Guarding `recalculateLongestStreaks` to raise-only would defeat its purpose: it exists to rebuild longest streak from restored history, and clamping it would leave the value permanently inflated by a rule that no longer exists.

### 4. Move the tail freeze with the reset condition

`streak-health-state` tracks a frozen `tailMisses` alongside `consecutiveMisses`, to answer "how exposed is this streak right now" rather than "what did the oldest stretch of history look like". Today, partial progress sets `tailSettled = true` because partial currently resets tolerance.

Once partial is neutral it must stop settling the tail, or the two would disagree: the engine would carry misses across a partial day while the badge treated that day as the end of the recent stretch. A user at two spent misses with a partial day in between would see a healthy badge on the morning their streak could break.

The freeze condition and the reset condition are the same condition. This change moves both to completion-only, together.

### 5. Extract the tolerance constant

Both per-habit loops test `consecutiveMisses >= 3` — the tolerance of two, plus one, inlined as a literal. `kStreakMissTolerance` already exists in `stats_provider.dart` and is used by both perfect-days walks.

Pointing the per-habit loops at it is not cleanup for its own sake. Two of the four walks silently ignoring the constant means changing the tolerance would produce an app where the perfect-days streak and the habit badges disagree, with nothing in the code to suggest why.

## Risks / Trade-offs

**A user loses a visible streak with no warning** → Real, unmitigated, and the accepted cost of the change. Bounded by the population in the proposal: tracked habits only, alternating pattern only, at most a month of history at the time of writing.

**Only one of the two loops gets updated** → The two walks would disagree about the same history, and because one computes current streak and the other longest, the symptom would be a habit whose longest streak is shorter than its current streak. Both loops are edited in the same task and covered by the same tests.

**The tail freeze is missed while the reset is changed** → Produces exactly the failure Decision 4 describes, and it fails quietly: a plausible-looking healthy badge on a streak about to break. Covered by the `completed, miss, partial, miss` scenario in the `streak-health-state` delta.

**`recalculateLongestStreaks` has no test coverage** → It is only reachable through backup restore, so the drop-on-restore behaviour is asserted by unit-testing the walk's outcome rather than by exercising a restore.

## Migration Plan

None. No schema change and no migration step — the new rule applies the first time `assignStreaks` runs after the update, which happens on the next cold start.

Rollback restores the previous values just as automatically, since streaks are derived from day history on every pass and nothing is accumulated. A user who lost a streak to this change would see it return if the change were reverted.
