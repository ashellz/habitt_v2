## Context

Today `InsightSheetFlow` (`lib/util/insight_sheet_flow.dart`) runs on app open and resume. For each of today's required habits it reads `HabitStatsProvider.statsForHabit(...).actionableInsight`, which comes from the strength calculator. It picks the single habit with the strongest signal and shows one `AdjustTargetDialog`. The value is the current goal ±10–35% (lower) or ±8–20% (raise). "Later" snoozes for 3 days and Apply for 7, both through `Habit.insightPopstonedUntil`.

Relevant facts about the data:

- `Habit` is both the habit's definition and **today's** day-state (`completed`, `amountCompleted`, `durationCompleted`, …). Day-state is cleared at rollover by `clearDayProgress()`.
- A `Day` keeps a **copy** of each habit for that date, so it stores that day's goal (`amount` / `duration`) together with that day's progress. 14 days of real history is a read of the `days` box.
- Day-state syncs by its own rules. Fields listed in `dayStateKeys` resolve together through `pickDayState` in `Habit.merge` (see `sync-day-state-resolution`). `healthManualOverride` is an existing per-day flag that rides along with that set of fields, without its own timestamp key.
- Completion compares against the goal in `updateHabitAmountCompleted`, `updateHabitDurationCompleted` and the goal-changed branch of `updateFromEdit`. Many readers use `habit.amount` / `habit.duration` directly: `habit_progress.dart`, the log dialog, notification text and the widget snapshot.
- Durations are stored in **seconds**.
- Streaks need no change: a lighter day sets `completed = true`, and both streak engines already count a completed day.
- Reminders are scheduled ahead with awesome_notifications and cancelled for today once the habit is completed (`cancelHabitNotificationsForDay`). The goal check-in notification uses the same pattern.

Design canvas: the Habitt Goal Check-in artifact (weekly sheet, lighter day with and without progress, notification, history).

## Goals / Non-Goals

**Goals:**
- Show every goal suggestion in one weekly sheet, with numbers the user already reaches on a typical day.
- Let a user lower **today's** goal in the evening, with a limited weekly allowance, so the day counts and the streak grows.
- Keep stats honest: real amounts are kept, and lighter days look different.
- Match the app's existing UI: the `NewDefaultDialog` card, `NewDefaultButton`, `MultipleOptionSelector`, Satoshi and emoji habit icons.

**Non-Goals:**
- Reminder-time suggestions ("an earlier reminder may help"). There's no logic for this and it isn't planned here.
- Suggestions for habits without a goal (yes/no habits), for time-of-day habits (bedtime and wake time), or for optional habits.
- Changing the streak engines, the miss tolerance or the strength formula.
- Lowering a goal for a past day, or setting a lighter day ahead of time (Apple's per-weekday goal schedule).
- Watch and Wear OS UI for lighter days. Those apps aren't on `main` yet. Once they land, their snapshot reads the effective goal and nothing more is needed.

## Decisions

### 1. Today's goal is a day-state field on `Habit`, read through "effective goal" getters

Add `int dayGoal` (0 = none) to `Habit`. It uses the habit's tracking unit: a count for amount habits, seconds for duration habits. Add the getters `effectiveAmount => dayGoal > 0 ? dayGoal : amount` and `effectiveDuration` (same pattern), and use them wherever progress is compared with the goal for **today**.

- Day-state handling:
  - `clearDayProgress()` and `clearDayState()` reset the field to 0.
  - `copy()` and `forDay` keep it, so the `Day` snapshot remembers it.
  - `merge` resolves it with `pickDayState('dayGoal', …)`, together with the progress it applies to. `'dayGoal'` joins `dayStateKeys`, with a timestamp stamped when it's set.
- Hive gets the next free index (`nextIndex` 57), and `toMap` / `fromMap` get the key (missing reads as 0). This is backward compatible: old payloads simply have no lighter day.
- Alternatives considered:
  - Writing the lighter goal into `amount`/`duration` and restoring it at rollover. This mixes the definition with day-state, would sync as a definition change, and breaks if rollover is missed.
  - A separate Hive box of overrides. That means another sync path and another restore path, for no gain.

### 2. Readers: today uses the effective goal, analysis uses the usual goal

| Reader | Goal it uses |
|---|---|
| Completion checks, `habit_progress.dart`, log dialog, habit card, notification progress text, widget snapshot | effective (today) |
| `Day` snapshots in history | the snapshot's own `dayGoal`, else its `amount`/`duration` |
| Check-in analysis, the strength score | the usual goal and the real amount (`amountCompleted`/`durationCompleted`) |

For a day's display, a lighter day counts as complete. The analysis scores it against the usual goal: 18 of 30 counts as a 0.6 day there. So the next weekly check-in can see that lighter days keep happening and suggest a lower usual goal. This is why "3 lighter days in 14" is a lower signal on its own (Decision 4).

### 3. The analysis lives in a pure service

`GoalCheckInAnalyzer` (`lib/services/goal_check_in_analyzer.dart`) takes the habit and its last 14 concluded calendar days (from the `days` box, today excluded) and returns `null`, or a suggestion with a direction (lower or raise), a value, and the facts needed for the reason text (days met, typical value, days past the goal). It has no Flutter and no providers, so it's fully unit-testable with fixtures.

- **Days used:** days the habit was scheduled, not skipped and not paused, whose snapshot goal (usual goal, not `dayGoal`) equals today's usual goal. Days from before the last goal change don't count.
- **Minimum history:** at least 7 such days. Otherwise no card.
- For each day, `v` is the real amount and `r = v / goal`.

### 4. Suggestion rules

- **All-or-nothing:** if at least 60% of the days below goal have `v = 0`, and fewer than 2 days had partial progress, return no suggestion.
- **Lower**, when either:
  - the hit rate (`r ≥ 1`) is below 40%; or
  - 3 or more of the 14 days were lighter days.

  Value: the median of the non-zero `v`, rounded down to a clean step (below). When only the lighter-day count triggered it, only the non-zero days below the goal are used, because the met days would put the median at the goal. It must end up below the usual goal and at least 1 step. Otherwise there's no suggestion.
- **Raise**, when the hit rate is at least 85% **and** `r ≥ 1.2` on at least 60% of days. Value: the median `v`, rounded down to a clean step. It's capped at 1.5× the usual goal and must be at least one step above it.
- **Agreement:** the same rule must also hold on the most recent 7 of those days (needing at least 4 of them). On those 7 days the lighter-day count for lower is 2 instead of 3. This stops one good or bad week from flipping the goal.
- **Clean steps** (in the habit's unit):
  - Amount: 1 below 10, 5 from 10 to under 100, 10 from 100 up.
  - Duration: 1 min below 10 min, 5 min from 10 min to under 2 h, 15 min from 2 h up.
- Alternatives considered:
  - Keeping the strength-based triggers with better math. Strength can't see the size of a shortfall, which is the whole point.
  - A mean instead of a median. One huge day would drag the suggestion up.

### 5. Weekly cadence and cooldowns

- **When it shows:** on app open or resume, when the main page is idle and no other sheet is open, at least 7 days after the sheet was last shown, and only if there's at least 1 suggestion. The last-shown date goes in `SharedPreferences` (`goal_check_in_last_shown`). If there's nothing to suggest, the clock doesn't restart, so the next open checks again (at most once a day).
- **Cooldowns per habit and direction:** `goal_check_in_cooldown_<habitId>_<lower|raise>` → a date.
  - Not now: 14 days for that direction.
  - Apply: 14 days for both directions. The 7-day minimum at the new goal already enforces most of this.
  - Closing the sheet (Later or the close button) counts as nothing: no cooldowns, and the cards come back next week.
- **Undo** on a card reverses its Apply (puts the old goal back) or its Not now (clears the cooldown) while the sheet is still open.
- **Migration:** `Habit.insightPopstonedUntil` is no longer read. It's kept in the model, because removing a Hive field would break old backups.
- Alternative considered: a fixed weekday, like Sunday evening. Rejected because the user might not open the app then, and a missed week would wait 7 more days.

### 6. Lighter-day eligibility, offered values and allowance

A pure `LighterDayPolicy` (`lib/services/lighter_day_policy.dart`) answers four questions: is the habit eligible now, which values to offer, how many lighter days are left this week, and which habit to pick when several qualify.

- **Eligible** when all of these hold:
  - the habit is required (not optional), tracks amount or duration (not time-of-day), is scheduled today, and isn't completed, skipped or paused;
  - the usual goal is at least 2 steps (2 units, or 2 minutes);
  - there are lighter days left this week;
  - at least one of these reasons applies:
    - (a) its previous scheduled day was missed or partial;
    - (b) its streak health shows misses (`consecutiveMisses > 0` on a running streak);
    - (c) its hit rate over the last 14 days is below 50% (same days as Decision 3, needing at least 4).
- **Values** (each rounded down to the step for the **usual goal's** size, with Decision 4's steps and a minimum of one step, so 6.25 min on a 25 min goal becomes 5 min; then deduplicated, keeping only values above the progress and below the goal; up to 3):
  - With progress `p` > 0: `p` (shown as "p · done", which completes the day at once), `p + (goal − p)/3`, and `p + 2(goal − p)/3`. Example: 18 of 30 min gives 18, 22, 26 (rounded 20, 25).
  - With `p = 0`: 25%, 40% and 60% of the goal. Example: 25 min gives 5, 10, 15.
- **Allowance:** 2 per habit per Monday-to-Sunday week, counted from the `Day` snapshots of this week where `dayGoal > 0`, plus today's live habit. It's derived from the data, so nothing extra is stored and it syncs on its own.
  - It's per habit: two lighter Reading days don't use up Running's.
  - It caps lighter days at 4 in any 14-day window, while 3 lighter days in 14 already trigger a weekly "lower your usual goal" suggestion (Decision 4). Someone who keeps needing lighter days is therefore moved to a lower usual goal instead of running out of allowance every week.
- **Choosing a habit** when several qualify: streak ends tonight first (Decision 6a), then missed yesterday, then highest progress ratio (the closest to finishing), then app order.

### 6a. A streak that ends tonight always gets an offer

Streak rules today (`computeCurrentStreak`, `kStreakMissTolerance = 2`):
- a completed day grows the streak and refills the tolerance;
- a partial day is neutral;
- a no-progress day uses up one miss;
- the 3rd miss in a row breaks the streak.

So when a habit already has 2 misses in a row (streak health `critical`), a no-progress today breaks its streak at midnight. This case is the most valuable moment for the offer, and it SHALL NOT be blocked by the reasons or the allowance:

- **At risk tonight** means the habit's own streak is above 0, its miss count is at the tolerance (`consecutiveMisses == kStreakMissTolerance`), and it has no progress today. The perfect-days streak counts too: when it is `critical`, every required habit with no progress today is at risk, because one of them staying at 0 makes today a miss.
- **With allowance left:** the normal lighter-day offer, but it comes first, with streak copy: the title "Your 12-day streak ends tonight" and the description "Even 5 minutes keeps it going." Completing a lighter goal grows the streak and refills the tolerance.
- **With the allowance used up:** a "save your streak" variant instead of a lighter goal. Any logged progress makes today partial, which is neutral, so the streak survives without growing. The sheet says "Log any amount to keep your 12-day streak". Its primary action opens the existing log progress dialog, and nothing is lowered. The notification uses the same wording with only the "Log progress" action. This doesn't use allowance, so the limit stays meaningful while the streak is still saved.
- **Earlier warning:** when the habit is at 1 miss (`fading`), reason (b) already makes it eligible, so the offer arrives a day before it's critical.
- **Yes/no habits** have no goal to lower. The existing streak-health warning on the streak widget and badge still covers them. That's unchanged and out of scope here.

### 7. Evening delivery: one notification, plus a sheet on open

- **Time:** a fixed 20:25 local time, deliberately not on the hour, so it doesn't arrive alongside other apps' 20:00 notifications. It doesn't follow the evening period reminder time. It can be turned on and off in notification settings as "Goal check-in", and is off when the master notification switch is off. Changing the time is not part of this change.
- **Notification:** `NotificationService.scheduleGoalCheckIn(day, habit, values)` schedules a single notification for today's evening, with a fixed id. It's re-evaluated after every progress change, app open, resume and rollover:
  - cancelled if no habit is eligible any more;
  - otherwise rescheduled with the current text, e.g. "Reading: 18 of 30 min".
- **Actions:** "Count it" (only when `p > 0`) sets `dayGoal = p` in the background through the existing pending-action queue pattern. "Choose a smaller goal" and a tap both open the app on the sheet. "Keep" dismisses it.
- **Tomorrow:** when the app isn't opened, nothing is re-evaluated. So on each evaluation a tentative notification is also scheduled for **tomorrow's** evening, for the habit that would be eligible if nothing gets logged (no-progress wording). It's replaced when the app next opens.
- **In-app sheet:** on open or resume at or after the evening time, when no other sheet is open, the lighter-day sheet shows for the chosen habit, at most once per habit per day (`lighter_day_shown_<id>_<date>`). It's the `NewDefaultDialog` layout:
  - the emoji icon, title and description;
  - a Usual → Today box;
  - a `MultipleOptionSelector` with the values;
  - "Keep X" and "Set to Y" buttons;
  - the tip row "N lighter days left this week".

  If both sheets are due on the same open, the lighter-day sheet goes first (it's time-sensitive) and the weekly sheet waits for the next idle open.
- Alternative considered: notification only. Rejected because the user asked for both, and people who keep notifications off would never see the offer.

### 8. Showing a lighter day

- **Habit card and day list:** a dashed outline and dashed check instead of the filled check, with the subtitle "Usual goal X". It's driven by `dayGoal > 0 && completed`.
- **Home week strip arc:** dashed when every habit is done and at least one was a lighter day.
- **Stats:** totals and averages use the real amounts. The completion rate counts a lighter day as completed, the same as the streak.

### 9. Where the code lives

`lib/widgets/goal_check_in/`:
- `goal_check_in_sheet.dart`, with each suggestion card in its own file;
- `lighter_day_sheet.dart`;
- `lighter_day_badge.dart`, the dashed check.

`lib/util/goal_check_in_flow.dart` replaces `insight_sheet_flow.dart`, keeping the same debounce and guard approach. `main_page.dart` swaps the flow in. `AdjustTargetDialog` and the strength-insight dialog text are deleted.

## Risks / Trade-offs

- **[Notification text goes stale:** progress synced from Health or from another device while the app is closed won't update the scheduled text.] → The text is re-evaluated on every open and every progress change. The tentative notification for tomorrow uses wording that holds at any progress level.
- **[Goal readers missed:** some code still reads `habit.amount` for today, so a lighter day looks incomplete there.] → Tasks include a grep audit of every `.amount` and `.duration` reader, plus tests on the completion paths.
- **[Gaming:** setting tiny goals every day.] → The 2-per-week allowance, the visibly different look, and the analysis scoring lighter days against the usual goal (so the weekly check-in suggests lowering the usual goal for good).
- **[Sync conflict:** two devices set different goals for the same day.] → `dayGoal` resolves inside the day-state set, using the same newest-timestamp rule as progress.
- **[Strength insights removed:** some users liked "push harder".] → Raise suggestions still exist, now based on actual over-achievement.

## Migration Plan

- The new field defaults to 0. Old backups and older app versions ignore or omit it. No data migration is needed.
- `insightPopstonedUntil` stays in the model, unused.
- Shared preferences: the old `habit_strength_insight_shown*` keys are left alone (no clean-up is needed).
- Rollback: reverting the change leaves stored `dayGoal` values unread. The habit then reads as partial for that day, which is the old behaviour.

## Open Questions

- Should week boundaries follow a week-start preference? Monday is used now, because the app has no such setting.
