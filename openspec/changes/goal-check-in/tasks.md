## 1. Today's goal on the model

- [x] 1.1 Add `int dayGoal` (default 0) to `Habit`: constructor, `copy()`/`forDay`, `toMap`/`fromMap` (a missing value reads as 0), `adoptDayState`, `clearDayProgress`, `clearDayState`
- [x] 1.2 Add `'dayGoal'` to `dayStateKeys` and resolve it with `pickDayState` in `Habit.merge`. Stamp `timestamps['dayGoal']` whenever it is set by the user
- [x] 1.3 Register the field in `lib/hive/hive_adapters.g.yaml` (next index 57) and run `build_runner`
- [x] 1.4 Add `effectiveAmount` / `effectiveDuration` getters and a `setDayGoal(int)` method that re-evaluates `completed` against the effective goal
- [x] 1.5 Make `updateHabitAmountCompleted`, `updateHabitDurationCompleted` and the goal-changed branches of `updateFromEdit` compare with the effective goal
- [x] 1.6 Unit tests: lowering to the current progress completes the habit, lowering above it does not, rollover clears it, the snapshot copy keeps it, merge resolves it with the day's progress, old maps read 0

## 2. Goal readers audit

- [x] 2.1 Grep every `.amount` / `.duration` reader used for today's progress and switch it to the effective goal: `habit_progress.dart`, `log_progress_dialog.dart`, `habit_completion.dart`, `habit_primary_action_button.dart`, `habit_notification_text_builder.dart`, `notification_text/rules/progress_rule.dart`, `widget_snapshot_builder.dart`
- [x] 2.2 Make past-day views read each `Day` snapshot's own `dayGoal`
- [x] 2.3 Confirm stats totals and the strength score keep using real values and the usual goal (no change, add a test)

## 3. Goal check-in analysis

- [x] 3.1 Create `lib/services/goal_check_in_analyzer.dart` (pure Dart): qualifying-day selection from `Day` snapshots (scheduled, not skipped or paused, same usual goal), the 7-day minimum, values compared with the usual goal
- [x] 3.2 Implement the clean-step rounding helper (amount and duration rules, duration in seconds), shared with the lighter-day policy
- [x] 3.3 Implement the all-or-nothing, lower (hit rate < 40%, or 3 or more lighter days) and raise (hit rate ≥ 85% and ≥ 120% of the goal on ≥ 60% of days, capped at 1.5×) rules, plus the 7-day agreement check
- [x] 3.4 Return the suggestion with its reason facts (days met, typical value, days past the goal, 14 daily marks)
- [x] 3.5 Add test fixtures for 14-day histories (stops short, all-or-nothing, over-achiever, exactly-on-goal, goal changed recently, lighter-day heavy, one bad week) and unit tests for every scenario in `specs/goal-check-in`

## 4. Weekly check-in sheet

- [x] 4.1 Add cooldown storage (`goal_check_in_cooldown_<id>_<lower|raise>`) and `goal_check_in_last_shown` in `SharedPreferences`, behind a small store class that has tests
- [x] 4.2 Create `lib/util/goal_check_in_flow.dart`, replacing `InsightSheetFlow`: the same debounce and guards, the 7-day cadence, collect all suggestions, skip habits in cooldown, show nothing when empty
- [x] 4.3 Build `widgets/goal_check_in/goal_check_in_sheet.dart` in the `NewDefaultDialog` style: title, subtitle, close button, scrolling cards, Later + Apply all footer
- [x] 4.4 Build `widgets/goal_check_in/goal_suggestion_card.dart`: emoji icon, name, reason, increase/decrease SVG, 14 marks, Current → Suggested box, Not now / Apply small buttons, applied/skipped state with Undo
- [x] 4.5 Wire Apply (goal change through `HabitProvider.updateHabit` + both cooldowns), Not now (one cooldown), Undo (revert) and Apply all
- [x] 4.6 Swap `InsightSheetFlow` for the new flow in `main_page.dart`. Delete `insight_sheet_flow.dart`, `AdjustTargetDialog` and the now unused strength-insight dialog text

## 5. Lighter-day policy and sheet

- [x] 5.1 Create `lib/services/lighter_day_policy.dart` (pure Dart): eligibility, the three reasons, offered values, the weekly allowance counted from this week's `Day` snapshots + today, priority between habits
- [x] 5.2 Add "at risk tonight" to the policy: own streak at the miss tolerance with no progress today, or the perfect-days streak critical. It ignores the reasons, ranks first, and falls back to "log any amount" when the allowance is used up
- [x] 5.3 Unit tests for every scenario in `specs/lighter-day-goal` (eligibility, values for 18/30 and 0/25, allowance, priority, at risk with and without allowance, perfect-days at risk)
- [x] 5.4 Build the "Log any amount to keep your N-day streak" variant of the sheet, opening `LogProgressDialog`, plus the streak copy for the at-risk lighter offer
- [x] 5.5 Build `widgets/goal_check_in/lighter_day_sheet.dart`: emoji icon, title, description, Usual → Today box, `MultipleOptionSelector` of values, "Keep X" / "Set to Y" (or "Count it") buttons, tip row with the lighter days left
- [x] 5.6 Show it from the flow on open or resume after the evening time, once per habit per day (`lighter_day_shown_<id>_<date>`), ahead of the weekly sheet
- [x] 5.7 Applying calls `setDayGoal` through `HabitProvider` (save the habit + today's `Day`, recalculate streaks, refresh the widget snapshot)

## 6. Evening notification

- [x] 6.1 Add a "Goal check-in" toggle (on by default, fixed time 20:25) to `NotificationsProvider` and its settings UI
- [x] 6.2 Add `NotificationService.scheduleGoalCheckIn` / `cancelGoalCheckIn` with a fixed id per evening, plus the tentative no-progress notification for tomorrow
- [x] 6.3 Re-evaluate the notification after progress changes, app open, resume and day rollover. Cancel it when nothing is eligible or notifications are off
- [x] 6.4 Handle the actions in `NotificationActionHandler`: "Count it" (queued like a pending completion when the app is not running), "Choose a smaller goal" / tap (open the app on the lighter-day sheet), keep (dismiss)

## 7. Lighter-day look

- [x] 7.1 Habit card and day list: a dashed outline check when `completed && dayGoal > 0`, and a "Usual goal X" subtitle
- [x] 7.2 Home week strip arc: dashed when all habits are done and at least one was lighter
- [x] 7.3 Dark mode check of all new widgets against `ColorProvider` (no hard-coded colours)

## 8. Localization and docs

- [x] 8.1 Add the new strings to the bottom of every ARB file (en, bs, de, es, fr, it, pt, tr) and run `flutter gen-l10n`
- [x] 8.2 Write `docs/goal_check_in.md`: analysis rules, cadence, cooldown keys, lighter-day data, allowance, notification
- [x] 8.3 Update `docs/backup_system.md` for the `dayGoal` day-state field
- [x] 8.4 Add a Goal Check-in section and maintenance rule to `CLAUDE.md`

## 9. Verification

- [x] 9.1 `flutter analyze` and `flutter test` pass
- [ ] 9.2 Ask the user to check on a device: the weekly sheet, the lighter-day sheet (partial and zero), the notification actions, history and sync between two devices
