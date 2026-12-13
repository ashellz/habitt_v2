## Context

The habit-strength insight system has three layers:

- **Layer 1 — signal**: an EMA strength (`alpha = 0.1`) with a consecutive-miss penalty, computed per scheduled day in `HabitStatsProvider._computeStats` and fed to `HabitStrengthCalculator.calculate`.
- **Layer 2 — classification**: `HabitStrengthCalculator.getActionableInsight` maps signals to `startSmall` (drop-based), `pushHarder` (≥30 entries, stable high strength), or `stayConsistent`.
- **Layer 3 — presentation**: `InsightSheetFlow` debounces, dedupes (one `(habit, insight)` per day via SharedPreferences), picks a best candidate across today's habits, shows the sheet, and applies the chosen recommendation.

Two bugs both reduce to a missing cooldown/grace primitive:

1. `startSmall` fires purely on `recentDropFraction > 0.15` with no grace, so a single miss (which the compounding EMA/penalty can push over the threshold) prompts a lower-target sheet the next day.
2. Applying a recommendation mutates `habit.amount`/`duration` but records nothing, so `pushHarder` recurs the next day. Only the "Later" path writes `insightPopstonedUntil` — and it does so without persisting.

A future goal-management system will own longer-term target progression; this change is deliberately the minimal, self-contained fix beneath it.

## Goals / Non-Goals

**Goals:**
- Prevent the lower-target insight from firing after a single off-day.
- Prevent repeat "increase again" prompts after the user applies a change.
- Make both the apply cooldown and the "Later" snooze persist across restarts.
- Zero data-model change (reuse `Habit.insightPopstonedUntil`).

**Non-Goals:**
- No `goal` field, increase ceiling/clamp, start-level picker, or goal-reached sheet (future goal system).
- No change to the EMA strength formula, the drop threshold, or the `pushHarder` classification.
- No per-insight-type snooze field — the single shared field intentionally suppresses all insights during a cooldown.

## Decisions

### 1. Grace gate lives in `getActionableInsight` (Layer 2), keyed on `dailyValues < 1.0`

Add the two-consecutive-not-completed check inside the calculator's `startSmall` branch, ANDed with the existing `recentDropFraction > 0.15`:

```
if (recentDropFraction > 0.15) {
  final n = dailyValues.length;
  final missedTwiceInARow =
      n >= 2 && dailyValues[n - 1] < 1.0 && dailyValues[n - 2] < 1.0;
  if (missedTwiceInARow) return HabitStrengthInsight.startSmall;
}
// falls through to pushHarder check
```

- **Why `< 1.0`, not `== 0`**: in `_dailyValue`, reaching the target yields ≥ 1.0, a full miss yields 0, and a partial yields `(actual/goal)*0.8` (< 0.8). `< 1.0` therefore means "did not reach target," catching both full misses and consistent under-shooting — the exact population lowering a target is meant to help. `== 0` would miss partial-shortfall users.
- **Why AND, not replace**: the drop supplies magnitude; the two-day gate supplies recency/confirmation. Keeping both makes the rule conservative and self-documenting, and specifically blocks the "one big miss yesterday tipped the 5-day drop over threshold" case.
- **Why Layer 2, not Layer 3**: `dailyValues` already lives in the calculator, which is pure and unit-tested. The flow layer has no per-day completion data and is concerned with presentation/dedup.
- **Why the last two entries are the right two**: `HabitStatsProvider._computeStats` excludes an incomplete "today" from the strength series, so `dailyValues.last` is the most recent *concluded* scheduled day. The gate thus reads "the two days that have already passed," matching the intent.
- **Fall-through is safe**: a habit with a large recent drop cannot satisfy `pushHarder` (which needs high strength, low variance, non-negative trend), so it resolves to `stayConsistent`.

Alternative considered: simply raising the `0.15` threshold. Rejected — thresholds are opaque and would still fire on a single large miss; the explicit gate is clearer and targets the actual failure mode.

### 2. Apply cooldown reuses `insightPopstonedUntil` on the persisted copy (Layer 3)

In `_applyRecommendation` and `_applyOptionalPushHarderUpdate`, set `updated.insightPopstonedUntil = DateTime.now().add(const Duration(days: 7))` on the same `habit.copy()` that is passed to `HabitProvider.updateHabit`. That path already routes through `updateHabitInDB → save()`, so the field persists, and the merge logic in `Habit` already carries `insightPopstonedUntil`.

- **Why reuse the field, not add one**: avoids a Hive model change / adapter regen / backup-merge + doc updates. The field is already gated at the top of `_evaluateAndMaybeShowInsight` for *all* insight types, which gives the desired "suppress everything while the new target settles" behavior for free.
- **Why 7 days**: a pragmatic placeholder that lets the EMA (`alpha = 0.1`) partially re-converge for a daily habit. The future goal system will replace this with occurrence-based logic. Documented trade-off below.

Alternative considered: a per-insight-type snooze (separate fields). Rejected for this change — it requires a model change and the all-insight suppression is actually desirable right after a target change.

### 3. Persist the "Later" snooze

The current secondary-button handler mutates `candidate.habit.insightPopstonedUntil` directly and calls `Navigator.pop` without `save()`/`updateHabit`, so the 3-day snooze is memory-only and lost on restart. Route it through `HabitProvider.updateHabit(candidate.habit.copy()..insightPopstonedUntil = now + 3d)` so it behaves like the apply cooldown.

## Risks / Trade-offs

- **7-day cooldown is calendar-based, not occurrence-based** → for infrequent habits (e.g., 2×/week) 7 days is only ~2 occurrences, a short window. Accepted as a placeholder; the future goal system will move to occurrence-based cooldowns. Documented so it is not mistaken for final behavior.
- **Reusing a single shared field means an apply cooldown also suppresses the opposite-direction insight** → this is intentional (strength must re-settle against the new target), and is captured as an explicit spec scenario so it is not later "fixed" by accident.
- **Grace gate could make lower-target rarer** → it only fires on a sustained (two-day) lapse plus a real drop. Erring toward not-nagging is the correct side for this feature; if it proves too quiet, the follow-up is to relax the drop threshold, not remove the gate.
- **Regression surface** → the `pushHarder` path and dedup logic are untouched; the only behavioral changes are the added gate and the two cooldown writes. Covered by new unit tests around `getActionableInsight` and the apply/Later handlers.
