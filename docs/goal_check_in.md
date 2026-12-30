# Goal Check-in

How Habitt suggests goal changes (the weekly check-in) and lets the user lower **today's** goal only (a "lighter day"). It replaces the old per-habit insight sheets that came from the habit strength score (`InsightSheetFlow`, `AdjustTargetDialog`, `HabitStrengthInsightTextService`, all deleted). The strength score itself is unchanged and still feeds stats.

OpenSpec change: `openspec/changes/goal-check-in/`.

## Pieces

| File | Role |
|---|---|
| `lib/services/goal_check_in_analyzer.dart` | Pure Dart. Reads 14 days of `Day` snapshots (`collect`), works out lower/raise suggestions (`analyze`), clean rounding steps (`GoalSteps`). |
| `lib/services/lighter_day_policy.dart` | Pure Dart. Who gets the evening offer, which values, the weekly allowance, "streak ends tonight", priority. |
| `lib/services/lighter_day_offers.dart` | Builds today's offers from `HabitProvider` (+ `StatsProvider` for the perfect-days streak). The evening time (20:25). |
| `lib/services/goal_check_in_store.dart` | Weekly last-shown date and cooldowns (in `DecisionStore`, synced), lighter-day sheet shown today. |
| `lib/services/goal_check_in_notifications.dart` | Schedules / cancels the 20:25 notification (today + a tentative one for tomorrow). |
| `lib/services/pending_day_goal_queue.dart` | Durable queue for the notification's "Count it" button (background isolate → app). |
| `lib/services/goal_suggestions.dart` | The weekly suggestions and their actions, shared by the sheet and Insights. |
| `lib/util/goal_check_in_flow.dart` | When the sheets show on the main page; applies the weekly sheet's actions. |
| `lib/widgets/goal_check_in/` | `GoalCheckInSheet`, `GoalSuggestionCard` (+ `GoalDaysChart`: 14 bars as high as what was logged, a dashed line for the current goal and a solid one for the suggested; answering moves one onto the other, Undo plays it backwards), `LighterDaySheet` (one habit, + `LighterDayGoalSelector`), `LighterEveningSheet` (several habits, one `LighterEveningCard` each), `LighterDayBadge` (dashed check). |
| `Habit.dayGoal` | Today's lighter goal, day-state. |

## Today's goal (`Habit.dayGoal`)

- `int`, 0 = none. Same unit as the usual goal: a count for amount habits, **seconds** for duration habits. Ignored for time-of-day habits (`hasDayGoal` is false). `hasDayGoal` is true only while `dayGoal > 0`, `dayGoal` is below the usual goal, and today's progress has not reached the usual goal.
- `effectiveAmount` / `effectiveDuration` return `dayGoal` while `hasDayGoal` is true, else the usual `amount` / `duration`. Everything that shows or judges **today's** progress reads these: completion (`updateHabitAmountCompleted`, `updateHabitDurationCompleted`, goal edits), `habit_progress.dart` (card pie + text, widget snapshot), the watch log `target` in the snapshot (`WidgetSnapshotBuilder`), the log progress dialog, the habit card displays, the timer pill / timer target, notification progress text, the category progress on the home page.
- Stats (`StatsProvider`, `HabitStatsProvider`, the strength score) and the analyzer keep the usual goal and the real logged values. A lighter day still counts as **completed** everywhere (streaks, perfect days, completion rate), because `completed` is true.
- `Habit.setDayGoal(goal)` sets it, stamps `timestamps['dayGoal']` and re-evaluates `completed`. `HabitProvider.setTodayGoal(id, goal, {context})` is the app entry point: saves the habit and today's `Day`, updates period counters, notifications and the perfect-days streak, like logging progress.
- Editing the usual goal to at or below the lighter goal, or changing the tracking type, clears it.
- Logging progress that reaches the **usual** goal (`updateHabitAmountCompleted` / `updateHabitDurationCompleted`, or tapping complete, which fills the usual goal) keeps `dayGoal` stored until day rollover, while `hasDayGoal` becomes false so the day behaves as a normal one: no lighter badge or "Usual goal" text, and it does not count toward the weekly lighter-day allowance or the analyzer's lighter-day count. If accidental full progress is later lowered back below the usual goal, `hasDayGoal` becomes true again and the lighter goal still applies.
- Day-state: in `dayStateKeys`, merged with the day's progress, reset at rollover, kept in `Day` snapshots so history knows the day was lighter. See `backup_system.md`.

## Weekly check-in

**Which days count** (`GoalCheckInAnalyzer.collect` + `qualifying`): the 14 calendar days before today, days the habit appears in a `Day` snapshot, not skipped, not paused/inactive, not deleted, and whose **usual** goal equals today's usual goal (days before the last goal change drop out). A day the habit was optional on (`Habit.isOptionalOn`) only counts when something was logged: skipping it was allowed and says nothing about the goal. At least 7 such days, else no suggestion. A day's value is the real amount logged, scored against the usual goal (a lighter day of 18 on a 30 goal is a 0.6 day).

**Which habits**: required or optional, amount or duration tracking, not sleep (minutes with a tolerance), goal > 0, not paused or deleted.

**Rules** (`GoalCheckInAnalyzer`):

- *All-or-nothing* → no **lower** suggestion: ≥ 60% of the below-goal days had nothing logged and fewer than 2 were partial. A smaller goal is the wrong advice for a habit that's done fully or not at all; the evening "a short one today?" offer covers those days. It never blocks a raise: a habit that usually goes past its goal and missed a day or two outright still gets one.
- *Lower*: hit rate < 40%, or ≥ 3 lighter days. Value: median of the non-zero values (only the non-zero **below-goal** days when the lighter days alone triggered it), rounded down to a clean step, must be < goal and > 0.
- *Raise*: hit rate ≥ 85% and ≥ 1.2× the goal on ≥ 60% of days. Value: median, capped at 1.5× the goal, rounded down, must be > goal.
- *Agreement*: the same rule must hold on the most recent 7 qualifying days (≥ 4 of them; lighter-day threshold 2 there).

**Clean steps** (`GoalSteps`): amounts 1 below 10, 5 below 100, else 10. Durations 1 min below 10 min, 5 min below 2 h, else 15 min. Lighter-day values use the step for the **usual goal's** size.

**When it shows** (`GoalCheckInFlow`): on main page open / resume / habit changes (debounced like the old flow, same guards: backup initialised and not syncing, at most 10 s, no streak celebration, no other check-in sheet open). An evaluation held back by the backup or the streak moment (which raises its gate on every launch and resume, right before the main page evaluates) runs again after `GoalCheckInFlow.retryDelay` (1 s) instead of waiting for the next habit change. After the streak moment asks for a store review (`StateProvider.reviewAskedAt`) the sheets wait `GoalCheckInFlow.afterReviewPause` (10 min): the system prompt can't be waited for and would otherwise land on top of a sheet. The 20:25 notification is still refreshed, when the sheet last showed 7+ days ago or missing, and only if at least one habit has a suggestion. Nothing to suggest doesn't restart the clock. The lighter-day sheet goes first when both are due.

**Several devices:** answers and the date are synced (see Local state keys). On open and resume the weekly sheet waits until the opening sync is through (`BackupProvider.isOpeningSyncPending`, `OpeningSyncWait`), at most 10 s, so an answer from the other phone arrives first. Offline or without a sync option it shows at once. Two phones opened within the same seconds can still both show it.

**Actions**: Apply sets the usual goal (`HabitProvider.updateHabit`) and starts a 14-day cooldown for **both** directions. Keep (labelled with the goal, "Keep 20m"; `notNow` in the code) is about one habit: it starts a 14-day cooldown for that direction. Undo (while the sheet is open) restores the old goal / clears the cooldown. Apply all applies every open card. **Later** (the sheet's second button) and closing are about the whole sheet and record nothing: every suggestion may be back in a week.

**In Insights** (Habitt Plus) every suggestion can be found at any time under "Goals to adjust" (`GoalsSection`), on the same `GoalSuggestionCard` as in the sheet and with the same actions and cooldowns. Don't build a second design for it. After "Keep" the card stays there with only its Raise / Lower button. It doesn't restart the weekly clock. While a habit is the focus (14 days), no goal change is suggested for it in either place; lighter days still are. The sheet stays free. The reminder after a miss leaves out the habit that the evening offer is about (see [advanced_stats.md](advanced_stats.md)).

## Lighter day (evening offer)

**Optional today** (`LighterDayOffer.optionalToday`): offered like any other on the habit's page (`LighterDayCard`), and listed in the combined evening sheet, with the "Optional" tag, when that opens for other habits. The app brings it up by itself (sheet, notification: `LighterDayOffer.prompts`) only when the habit's own streak ends tonight. The perfect-days streak never counts as a reason, since the habit can't end it. A skipped optional day isn't a missed one for reason 1.

**Eligible** (`LighterDayPolicy.evaluate`): amount/duration, due today, not completed / skipped / paused, no lighter goal yet today, usual goal ≥ 2 steps, lighter days left this week, and one reason:

1. the previous scheduled day was missed or partial,
2. the habit's streak has misses (`HabitProvider.consecutiveMissesFor` > 0 on a running streak; read from the past days when `assignStreaks` hasn't run yet this session, e.g. a cold start later the same day),
3. hit rate over the qualifying recent days < 50% (≥ 4 days).

**Streak ends tonight** (always qualifies, ignores the reasons and the allowance): nothing logged today and either the habit's own streak is at `kStreakMissTolerance` misses, or the perfect-days streak is (`StatsProvider.perfectDaysTailMisses`). A no-progress day would be the 3rd miss and break it. With lighter days left: the normal offer, titled "Your N-day streak ends tonight". With none left: the **save streak** variant, "Log any amount to keep your N-day streak", opening the log progress dialog: a partial day is neutral for the streak, so it survives without growing and no allowance is used.

**Values** (`offeredValues`, up to 3): with progress *p*: *p* itself ("18 · done", completes today at once), *p + ⅓(goal−p)*, *p + ⅔(goal−p)*. With nothing logged: 25%, 40%, 60% of the goal (at least one step).

**Allowance**: 2 per habit per Monday-to-Sunday week, counted from this week's `Day` snapshots with `hasDayGoal` (`lighterDaysThisWeek`). Derived from the data, nothing extra stored, syncs on its own. 2 a week caps it at 4 in 14 days, and 3 lighter days in 14 already make the weekly check-in suggest lowering the usual goal.

**Priority** (`sorted`): streak ends tonight, then missed yesterday, then closest to the goal, then list order.

**In the habit's details** (`LighterDayCard`): from 20:25 on, a habit that qualifies shows the same title and text (`lighterDayText`) next to an icon (ice on light blue when a streak ends tonight, the falling arrow when it was partly done, a moon when nothing was) with a button that opens the same sheet, also after the sheet was closed. The save streak variant opens the log progress dialog directly. Once lowered, the details show today's goal and "Usual goal X", like the habit card. Opening it there counts as shown today. Not in Insights: that is about weeks and part of Plus, this is about tonight and free.

**In-app sheet**: on open / resume from **20:25** on, from the offers not yet shown today (`lighter_day_shown_<id>_<date>`), once per habit per day. `LighterDayPolicy.evening` decides:

- No offer that `prompts`: nothing opens.
- One: `LighterDaySheet` for that habit. A habit that is optional today isn't added to it.
- Two or more: `LighterEveningSheet` with every offer in priority order, also the habits that are optional today. Each listed habit is marked as shown.

An offer that only comes up later the same evening opens a sheet again, without the habits already shown.

**Combined sheet actions** (like the weekly sheet): each card has its own button, "Apply", or "Count it" when the picked goal is already reached, and Undo afterwards (`setTodayGoal(id, 0)`, so the lighter day isn't used up). A card in the save streak variant has "Log progress" instead: the dialog opens over the sheet, and the card changes once something is logged. The line under the name is progress against today's goal ("0m / 40m"); once lowered it counts against the lighter goal, with "Usual goal X" in green like the habit card. Every card starts with a goal picked, the same one as in the single sheet (`LighterDayOffer.suggested`: what is already done, else the middle value). **Apply all** lowers every open card; tapping the picked goal clears it and leaves that habit out. There is no "Keep" per card (it would record nothing, closing does the same) and no "don't ask again".

## Notification

- `GoalCheckInNotifications.refresh` runs from every flow evaluation (app open, resume, habit changes) and after saving notification settings. It schedules one notification for **20:25 today** for every offer that `prompts`, by priority (only before 20:25; after that the in-app sheet covers it) and cancels it when nothing is eligible.
- Tomorrow: a tentative notification for 20:25 tomorrow for the first habit not done today that is due tomorrow (it would be "missed yesterday" with no progress). One that is optional today or tomorrow only when its streak would end tomorrow. Replaced on the next evaluation, so it only fires when the app isn't opened.
- **One habit**: its progress as the title, the buttons below. **Two or more** (`textFor`): one text for all, buttons **Choose** (combined sheet) and **Not today** (dismiss, the `GOAL_KEEP` action). No "Count it": it would be unclear which habit it counts, and lighter days would be used up unseen.
  - A habit's own streak ends tonight (the longest, if several): "Your 12-day streak ends tonight", that habit by name, and how many others can get a lighter goal.
  - The perfect days end tonight (`LighterDayOffer.perfectDaysAtRisk`): the same title, but the text names the habits that aren't done, since those days only survive when every required habit gets some progress.
  - Otherwise: "A lighter evening?" and the habits that aren't done (two names, then a count).
- Tomorrow's is always about one habit.
- Fixed ids `1950000000` (today) and `1950000001` (tomorrow), payload `notification_type = goal_check_in`, `habit_id`, `habit_day`, `goal` (the progress at scheduling time); for several habits, those of the first.
- Buttons for one habit: **Count it** (only with progress; `SilentBackgroundAction` → `PendingDayGoalQueue` → `setTodayGoal` when the app drains, entries for a past day are dropped), **Choose a smaller goal** / **Log progress** (opens the app; `GoalCheckInFlow.requestLighterDay` shows that habit's sheet right away, or the combined one when several habits have an offer by then, also when they were already shown today; the main page listens to `GoalCheckInFlow.requestedHabit`), **Keep** (dismiss).
- Off when `NotificationsProvider.isGoalCheckInEnabled` is false: its own toggle ("Goal check-in" in notification settings, on by default, key `notifications_goal_check_in_enabled`) and the master switch. Onboarding shows the same toggle to people who say a missed day is what breaks their streak (`MissedAnswerStep`).

## How it looks

- Habit card: a completed lighter day shows `LighterDayBadge` (dashed ring + check) instead of the filled checkmark, and "Usual goal X" next to the progress text.
- Weekly card: buttons read just **Raise** / **Lower** (the panel above shows the values). The suggested value is Habitt green for a raise and orange (`cp.mid`, like the partial days) for a lower, fixed whatever the theme. Answering leaves one solid line. Apply moves the dashed line up or down to the suggested one, turning solid on the way; the days change colour as it passes them and the new value gets "Raised" / "Lowered". Keep moves the suggested line back onto the current goal, with no label. Where the lines meet, the line and value that stay pulse once. Undo is a small secondary button and plays it back. Haptics: a light impact when the change starts, a medium one where the lines meet, a selection click on Undo.
- Lighter-day sheet: the value equal to today's progress (completes at once) carries the habit card's check next to its label (`Checkmark`: off, the inverted on once picked), and the selection turns accent on it. The secondary button is **Close**.
- Home week strip: the day's arc is dashed when every habit is done and at least one with a lighter goal (`HabitProvider.dayHasLighterGoal`).

## Local state keys

| Key | What |
|---|---|
| `user_decisions` | `goalSheetShown`: when the weekly sheet last showed. `goals`: per habit and direction, when it was answered, or undone. An answer counts for 14 days. Synced and in every backup, see [backup_system.md](backup_system.md) § "Decisions" |
| `goal_check_in_last_shown`, `goal_check_in_cooldown_<habitId>_<lower\|raise>` | From before the sync: read once by `DecisionStore`, then unused |
| `lighter_day_shown_<habitId>_<yyyy-MM-dd>` | the lighter-day sheet showed for that habit that day |
| `notifications_goal_check_in_enabled` | the notification toggle |
| `pending_day_goals` | queued "Count it" presses |

All device-local, never synced. The old `habit_strength_insight_shown*` keys and `Habit.insightPopstonedUntil` are no longer read (kept, harmless).
