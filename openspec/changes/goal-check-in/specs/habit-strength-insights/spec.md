## REMOVED Requirements

### Requirement: Lower-target insight requires a sustained lapse
**Reason**: Strength-gated goal sheets are replaced by the weekly goal check-in. Its suggestions come from the real logged values at the current goal, not from the strength score.
**Migration**: The lower and raise rules live in the `goal-check-in` capability. `HabitStrengthInsight` is no longer used to trigger any sheet.

### Requirement: Applying a recommendation starts a cooldown
**Reason**: Replaced by per-direction cooldowns in the weekly goal check-in.
**Migration**: See "Card actions, cooldowns and undo" in `goal-check-in`. `Habit.insightPopstonedUntil` stays in the model but is no longer read.

### Requirement: The "Later" snooze persists
**Reason**: The per-habit insight sheet and its "Later" action are removed. Closing the weekly check-in records nothing, and Not now is a per-direction cooldown.
**Migration**: See "Card actions, cooldowns and undo" in `goal-check-in`.
