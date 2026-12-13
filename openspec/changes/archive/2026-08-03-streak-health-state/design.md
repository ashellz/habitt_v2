## Context

Habitt runs two independent streak engines.

**Perfect-days** — `computeCurrentStreak` in `lib/providers/stats_provider.dart`. Walks day history newest to oldest. A `perfect` day increments the streak and resets miss tolerance to `kStreakMissTolerance` (2). `partial` and `none` are neutral: they neither extend nor break, and crucially do not reset tolerance. A `miss` consumes tolerance; the third consecutive miss ends the run.

**Per-habit** — `assignStreaks` in `lib/providers/habit_provider.dart`. Same tolerance of 2, but different treatment of partial progress: any logged amount or duration resets `consecutiveMisses` to `0`, where the perfect-days engine treats the same day as neutral.

Both engines exclude today, because today is almost never complete at the time it is checked. Both compute exactly the counter this change needs — `kStreakMissTolerance - missesLeft` and `consecutiveMisses` respectively — and both discard it as a loop-local variable.

The user-facing consequence is that miss tolerance is entirely invisible. A user one miss from losing a long streak sees the same widget as a user with full slack.

## Goals / Non-Goals

**Goals:**

- Surface the existing tolerance state through derived values only — no persisted field, no Hive schema change, no backup or sync surface change.
- Make the displayed state reflect activity logged today, not a value frozen at midnight.
- Teach the tolerance rule through copy that responds to the user's own progress, rather than through a separate explainer UI.
- Keep the change fully revertable in isolation: nothing here writes to Hive.

**Non-Goals:**

- Unifying the two engines' partial-progress semantics. Deferred; see Decision 5.
- Backfilling day records for periods the app was not opened. Deferred; see Decision 6.
- Streak-risk notifications. Deferred; depends on this change's derivation landing first.
- Any change to `StreakCalendar`, the habit details page, or the Hive models.

## Decisions

### 1. Derive the counter; do not persist it

Adding a `missesUsed` field to `Habit` would require regenerating the Hive adapters, extending the `timestamps` map, handling the field in `Habit.merge`, and updating `docs/backup_system.md` — all for a value that is recomputed from full day history on every `assignStreaks` run anyway. A persisted copy would be a second source of truth that can drift from the history it was derived from.

Instead:

- Perfect-days: `computeCurrentStreak` returns a record of `(streak, tailMisses)`. Cached next to `_perfectDaysStreak` under the existing `_dataVersion` invalidation.
- Per-habit: `assignStreaks` writes its already-computed `consecutiveMisses` into an in-memory `Map<int, int>` on `HabitProvider`, exposed through a read-only accessor. `assignStreaks` already runs on cold start, day rollover, backup restore, and habit edits, so the map stays fresh with no new call sites.

*Alternative considered:* persist on `Habit`. Rejected — the schema, sync, and backup cost is disproportionate to a value that is cheap to derive and already computed.

### 2. Capture tail misses before the first perfect day, not at loop end

`missesLeft` resets on every `perfect` day. Reading it after the walk completes yields the tolerance state of the *oldest* segment of history, which is unrelated to the user's current risk.

The needed value is the number of misses accumulated between the present and the first `perfect` day encountered walking backwards. It must be captured at that moment and then frozen for the remainder of the walk.

This is the single most likely place for the implementation to be subtly wrong, and it fails quietly — the widget would show a plausible but incorrect state. It is covered by dedicated scenarios in the spec.

**The same trap applies to the per-habit walk**, which was missed when this design was first written and caught during implementation. `assignStreaks` resets `consecutiveMisses` on every completion, so its value when the walk ends describes the oldest stretch of history. A habit whose history reads `miss, miss, completed, completed` would report two spent misses when the true tail is zero — a habit in perfect standing shown as frozen. Both walks need the same freeze-on-first-reset treatment.

For the per-habit walk the freeze point is completion *or* partial progress, since both currently reset tolerance there. That is deliberately tied to the live break rule rather than to the perfect-days rule, so the badge never claims a risk the engine would not act on. Decision 5's unification moves the reset condition and the freeze condition together.

### 3. Fold today's live status into the state

`tailMisses` is fixed from midnight to midnight, because today is excluded from the streak computation. Displaying it unmodified would mean a user at two misses who completes everything at 9am is warned for the rest of the day.

The rendered state is therefore `f(tailMisses, todayStatus, streak > 0)`. Today's status comes from `StatsProvider.getDayCompletionStatuses`, which already classifies today from the live habit set and shares the same cache invalidation.

`StreakBadge` already establishes this pattern with its optimistic `streak + (streak > 0 && completed ? 1 : 0)`. This extends the same idea from the number to the state.

### 4. Split copy by today's progress instead of building an explainer

Partial progress behaves differently from both completion and a miss, and no current UI conveys this. Rather than adding a tooltip or an onboarding step, the supporting copy varies by whether today has no progress or partial progress:

| Tail misses | Today | Message intent |
|---|---|---|
| 1 | nothing logged | The streak is slipping |
| 1 | partial | Softer — finish what is started |
| 2 | nothing logged | Last chance to save the streak |
| 2 | partial | Finish today to increase the streak |

The user at two misses sees the message soften the instant they log something. The rule is taught at the moment it is useful and costs no additional surface.

The wording distinction in the last row is deliberate and load-bearing. At two misses with partial progress the streak is **not** about to be lost — partial is neutral, so the break is already averted for today. What completion buys is resetting tolerance and incrementing the streak. Copy claiming the streak is at risk would be false, and users who notice would learn the wrong rule.

*Alternative considered:* a tooltip explaining tolerance. Rejected — it explains the rule where the user is not making a decision, whereas state-varying copy explains it exactly where they are.

### 5. Per-habit partial semantics stay divergent in this change

The per-habit engine resets `consecutiveMisses` on partial progress; the perfect-days engine treats partial as neutral. These should be unified on the perfect-days rule, and that is a decided intention — but not here.

Unification changes the persisted `habit.streak` and `habit.longestStreak`, and `assignStreaks` recomputes from full history on every app open, so there is no epoch guard that can grandfather existing values. Users whose history alternates miss / partial / miss on amount- or duration-tracked habits would find their streak shortened after the update. That is a data-mutating change with a different revert profile than this one, and it belongs in its own change.

An epoch-keyed split rule — old semantics before the update date, new semantics after — was considered and rejected. It is roughly three lines of code, so the cost is not implementation; it is that a single streak run would be governed by two different break rules permanently, in two call sites, for every future reader. For an app one month old with a small user base, where the affected pattern additionally requires an amount- or duration-tracked habit, the permanent complexity outweighs the transient loss.

This change is unaffected by the deferral. The perfect-days engine already treats partial as neutral, so all copy shown by `NewPerfectDaysStreak` is accurate today. `StreakBadge` is icon-only and makes no claim that unification would contradict.

### 6. Accept under-triggering until backfill lands

Days on which the app is not opened are never materialized. `_fillToday` creates only today's record, and the day-rollover path saves only `lastOpenedDate`. `getHabitsFromDay(..., hydrateMissing: true)` does materialize missing past days as misses, but only when a view asks for that specific day; the streak computation reads `daysBox.values` directly and never triggers hydration.

Two users with identical behaviour therefore end up with different streaks depending on whether one of them happened to scroll back through a calendar. That is a pre-existing correctness bug, and fixing it means writing records into Hive — a different risk profile that must be revertable on its own.

Consequence for this change: the fading and critical states reach only users who open the app and do not complete, not users who are absent. Every state shown is correct; there are simply fewer of them than there will be once backfill lands.

### 7. Optimistic `+1` is guarded by `streak > 0`

The perfect-days number excludes today, so without an optimistic increment the copy would promise the streak will increase while the number sits still.

The guard matters: applied unguarded, a user's first-ever perfect day would make the widget pop into existence mid-day reading "1 Days Streak", then it would need to survive the rollover consistently. `StreakBadge` already declines to show `1` for a habit's first completion, and the widget's existing hide-at-zero rule already establishes that a zero streak shows nothing. Matching both, the first streak becomes visible the day after — as does its celebration.

`maybeCelebratePastDayStreak` anchors on yesterday, so the optimistic increment and the celebration dialog could otherwise signal the same increment twice.

## Risks / Trade-offs

**Tail-miss capture is read at the wrong point in the walk** → Fails silently with a plausible-looking wrong state. Covered by explicit spec scenarios including the "perfect day earlier in history" case; unit-test the pure function directly rather than through the provider.

**The in-memory per-habit map goes stale** → A habit shows the wrong icon. `assignStreaks` is the sole writer and already runs on every path that can change streak state (cold start, rollover, restore, habit edit, completion). The accessor returns `0` for unknown ids so a stale or missing entry degrades to "healthy" rather than to a false alarm.

**Session copy cache keyed only on locale** → `_sessionPraise` is currently a `static` keyed on locale alone. Left as-is, a state change mid-session would keep displaying the previous state's line. Key the cache on `(state, locale)`.

**Fading and critical states rarely appear in practice** → Accepted for this change; resolved by the backfill change. Worth verifying against real data before concluding the feature does not work.

**Users learn the wrong rule from the partial copy** → Mitigated by Decision 4's wording distinction. This is the one place where imprecise copy actively teaches something false, so the critical-with-partial string should not be reworded without revisiting that reasoning.

**Removing the orphaned `showStreakBadge` key** → The key is wired to nothing in code; only the `streak-badge-entry-animation` spec text refers to it, corrected in this change's delta. No user-visible behaviour changes.

## Migration Plan

None. No schema change, no persisted data written, no migration step. Reverting the change restores previous behaviour exactly, because nothing in it writes to Hive.
