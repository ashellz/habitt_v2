## Why

Goal suggestions today come from a separate insight sheet per habit (`InsightSheetFlow`), shown one at a time on app open. They are driven by the smoothed habit-strength score, not by what the user actually logged. A strength score can't tell "did 25 of 30 every day" from "did 30 some days and nothing on others", so the suggested numbers (a flat −10 to −35% or +8 to +20%) feel arbitrary. Every suggestion also changes the goal for good. There is no way to say "not a 30-minute day, but I still want today to count", which Apple Fitness has offered for years with its one-day Move goal change.

This is ClickUp task 14 ("Merge insight sheets into one 'all recommendations' sheet"), widened to redesign how goal suggestions work, not only where they show.

## What Changes

- **Weekly check-in sheet** replaces the per-habit insight sheets. Once a week, one sheet lists every goal suggestion. Each habit gets a card with:
  - its 14-day history;
  - the reason in plain words;
  - Current → Suggested;
  - Apply and Not now buttons, each with Undo;
  - an "Apply all" button for the whole sheet.
- **Suggestions come from what the user logged.** They use the last 14 days at the current goal: how often the goal was met, the median of what was really done, and how often the user went well past the goal. The suggested number is a goal the user already reaches on a typical day, rounded to a clean step.
  - A suggestion needs both the 14-day window and the latest 7 days to agree.
  - After Not now, the same direction is not suggested again for that habit for 2 weeks.
- **No suggestion for all-or-nothing habits.** When most missed days are zeros (the user does it fully or not at all), a smaller goal is the wrong advice, so no card is shown. The evening "a short one today?" prompt covers those days instead.
- **Lighter day (today-only goal).** For an amount or duration habit that is behind in the evening, the user can lower **today's** goal. The usual goal stays as it is.
  - With some progress, they can count what they did as today's goal, or pick a smaller goal still above it to finish tonight.
  - With no progress, they pick a short goal (about 25%, 40% or 60% of the usual one).
  - A lighter day completes the habit, so the streak grows instead of pausing.
- **Limited allowance.** At most 2 lighter days per habit per week, shown as "N lighter days left this week". This follows research on emergency reserves, where a small allowance improves follow-through.
- **When the lighter-day offer appears.** Only when there's a reason: the habit was missed or only partly done on its previous scheduled day, its streak is at risk, or its goal was met on fewer than half of the recent days. It never appears for every habit every evening.
  - It comes as one evening notification, with "Count it" and "Choose a smaller goal" actions.
  - If the user opens the app that evening instead, it shows as the same sheet.
- **Lighter days look different in history.** The day's arc on the home week strip and the habit's check are dashed, and the habit row shows "Usual goal X". Stats keep the real amounts.
- **Removed:** the strength-driven `startSmall` / `pushHarder` goal sheets, their percentage math, and the "motivation only" sheet for habits without a goal. The habit strength score itself stays. It still feeds stats and text.

## Capabilities

### New Capabilities
- `goal-check-in`: the weekly sheet. Covers when it shows, which habits get a card, how lower and raise suggestions and their values are worked out, rounding, cooldowns, and apply / not now / undo / apply all.
- `lighter-day-goal`: the today-only goal. Covers the data and how it affects completion, which habits are eligible and when, the offered values, the weekly allowance, the evening notification and in-app sheet, and how lighter days show in history and sync.

### Modified Capabilities
- `habit-strength-insights`: the strength-gated lower-target insight, its cooldown and the "Later" snooze are removed. The weekly check-in replaces them.

## Impact

- **Model (Hive):** a new day-state field on `Habit` for today's goal (0 = none), registered in `hive_adapters.g.yaml` and regenerated. It is copied into `Day` snapshots, reset at day rollover, and merged as day-state during sync and backup. That means updating `docs/backup_system.md`.
- **Completion and progress:** everything that compares progress with the goal reads an "effective goal" (today's goal if set, otherwise the usual one). That covers:
  - `Habit` completion updates;
  - `habit_progress.dart`;
  - the log progress dialog and the habit card;
  - notification progress text;
  - the widget snapshot.

  Stats and the check-in analysis keep using the usual goal and the real amounts.
- **Replaced:** `InsightSheetFlow` and `AdjustTargetDialog`, with a new check-in flow, analysis service and sheet widgets under `widgets/goal_check_in/`.
- **Notifications:** a new evening goal check-in notification in `NotificationService`, with its own on/off setting, cancelled when the habit is completed. Its actions are handled in `NotificationActionHandler`.
- **UI:**
  - The week strip and habit card get a "lighter day" look.
  - New ARB keys in all locales, added at the bottom.
- **Docs:** a new `docs/goal_check_in.md`, plus a section and maintenance rule in `CLAUDE.md`.
- **Tests:**
  - unit tests for the suggestion analysis, rounding, cooldowns, eligibility, allowance counting and effective-goal completion;
  - fixtures for 14-day histories.
- Nothing new leaves the device.
