## Why

The habit-strength insight sheets (lower-target / push-harder) surface too aggressively and without any cooldown after the user acts on them. Two concrete flaws hurt the experience today:

1. **Single-slip over-reaction** — missing a habit for one day drops habit strength enough that the "lower your target" (startSmall) sheet can appear the very next day, punishing a normal off-day.
2. **Repeated nagging after acting** — when the user applies an increase, nothing records that a target change just happened, so the "increase your target" (pushHarder) sheet reappears the next day telling them to increase again.

Both trace to a single missing primitive: a cooldown after a target-change suggestion is acted on, plus a grace so one lapse isn't treated as a trend. This is a small, self-contained fix that improves the shipping app now and lays clean groundwork for the future goal-management system (which will own longer-term target progression later).

## What Changes

- **Grace gate on the lower-target (startSmall) insight**: it now only fires when the habit was *not completed on the two most recent concluded scheduled days* **in addition to** the existing recent-strength-drop threshold. A single off-day can no longer trigger it.
- **Cooldown when a recommendation is applied**: applying any target-change recommendation (increase, decrease, or the optional→required "level up") suppresses *all* insight sheets for that habit for 7 days, giving the strength signal time to re-settle against the new target. This kills the "increase again tomorrow" loop.
- **Persist the "Later" snooze**: the existing "Later" action's 3-day snooze is currently written to the in-memory habit object without persisting, so it is lost on app restart. Route it through the habit provider so it survives restarts, consistent with the Apply cooldown.

Non-goals (explicitly deferred to the future goal system): no new `goal` field, no increase ceiling/clamp, no start-level picker, no goal-reached sheet.

## Capabilities

### New Capabilities
- `habit-strength-insights`: When and how the habit-strength insight sheets (lower-target, push-harder) are surfaced, gated, and suppressed after being acted on — covering the single-slip grace gate, the post-apply cooldown, and snooze persistence.

### Modified Capabilities
<!-- None: no existing spec covers this behavior. -->

## Impact

- `lib/util/habit_strength_calculator.dart` — `getActionableInsight()` gains the two-consecutive-not-completed grace gate on the startSmall branch.
- `lib/util/insight_sheet_flow.dart` — `_applyRecommendation()` and `_applyOptionalPushHarderUpdate()` set a 7-day cooldown on the persisted habit copy; the "Later" (secondary) action is routed through `HabitProvider.updateHabit` so its snooze persists.
- Reuses the existing `Habit.insightPopstonedUntil` field — **no Hive model change**, no adapter regeneration, no backup-merge or `docs/backup_system.md` changes.
- Existing unit tests under `test/` for the strength calculator / insight text service; new coverage for the grace gate and cooldown.
