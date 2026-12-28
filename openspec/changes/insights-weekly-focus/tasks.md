# Tasks

## 1. Mockups

- [x] 1.1 Make mockups in light and dark of: the new Insights page (nothing yet, suggestion, running focus, result, locked), driver page, recap totals, goal check-in sheet and Home cards; done when the owner has approved them. Groups 2, 5 to 8 build their screens from them

## 2. Recap

- [x] 2.1 Count the longest streak from its real start (design D9); verify with unit tests for a streak across two months, one longer than the month, one that continues later, and a year
- [x] 2.2 Add amount, time and unit to `InsightRecord`; verify with tests that sleep and time-of-day habits are left out and that 5 years of history stay within the existing time budget
- [x] 2.3 Calculate totals and their change; verify with unit tests for a changed unit, partial days and periods that can't be compared
- [x] 2.4 Show them on the recap page and its locked version, with count-up; verify with widget tests, including reduced motion and "still going"
- [x] 2.5 Add the strings with the `arb-translate` skill and update `docs/advanced_stats.md`; verify with `flutter analyze` and `flutter test`

## 3. Driver

- [x] 3.1 Build the driver analyzer (design D1); verify with unit tests for each check
- [x] 3.2 Repeat the simulations as fixed-seed tests; verify that at most 10 % ever see a false driver and at least 90 % see a real one. If not, change the thresholds and design D1 first

## 4. Trends

- [x] 4.1 Build going well and slipping, up to the last Sunday; verify with unit tests for the week boundary, pauses and unused weeks, and with the simulation for false slips
- [x] 4.2 Build the weekday pattern; verify with unit tests and the simulation from design D3
- [x] 4.3 Build "take this day off" for daily and weekly schedules, with undo; verify with tests that past days and streaks keep their result and that it reaches backup and sync like any schedule edit

## 5. Goal suggestions and their sheet

- [x] 5.1 Move the suggestions and their actions into a service shared by the sheet and Insights; verify that the existing goal check-in tests pass unchanged
- [x] 5.2 Rebuild the goal check-in sheet from the mockup; verify with widget tests for lower, raise, applied, skipped, undo and Apply all
- [x] 5.3 Add the strings and update `docs/goal_check_in.md` and `docs/design.md`; verify that German and French fit on a small phone

## 6. Insights page

- [x] 6.1 Rebuild the page in the new order with going well, slipping, weekday and goal suggestions; verify with widget tests for each state, including nothing slipping and too few days
- [x] 6.2 Add the driver card and its page with the pairs behind it; verify with widget tests for driver, only connections and neither
- [x] 6.3 Remove the "After a miss" section and the slowest habit; verify that no unused code or strings are left
- [x] 6.4 Update the locked versions; verify with widget tests that they name no habit and hint at nothing
- [x] 6.5 Add the strings, checking that no language claims a cause, and update `docs/advanced_stats.md`, `docs/habitt_plus.md` and `docs/design.md`; verify with `flutter analyze` and `flutter test`

## 7. Weekly focus

- [x] 7.1 Add `kWeeklyFocusEnabled`, off, and save the focus, results and "Not now" in `InsightsStore` with the time of each decision (design D6); verify with unit tests for flag off, restart, a clock set back and unreadable data
- [x] 7.2 Build the choice of candidates and the result; verify with unit tests for the order, a direct fix instead, 4 weeks of Not now, pause, deletion and fewer than 8 logged days
- [x] 7.3 Add the focus section with suggestion, running, result and past results; verify with widget tests
- [x] 7.4 Add result and suggestion to the Home card; verify the order, the end of the week and the stop after two ignored ones
- [x] 7.5 Add the strings and update `docs/advanced_stats.md`, `docs/support_asks.md` and `CLAUDE.md`; verify with `flutter analyze` and `flutter test`

## 8. Nudge

- [x] 8.1 Work out for which habits it is offered, and which day gets it; verify with unit tests for first and second miss, fixed days with a gap (Friday to Monday), "yesterday" or "last time", pause and logging later
- [x] 8.2 Give the first reminder of that day the nudge's text; verify with tests that the time and number of reminders don't change and alarms stay the same
- [x] 8.3 Add the nudge for habits without reminders at 12:00, 16:00 or 18:00; verify with tests for each time of day, one a day and for an evening goal check-in on the same day
- [x] 8.4 Add the switches in Insights and the notification settings, and stop it without Plus; verify with tests for each
- [x] 8.5 Add the strings and update `docs/advanced_stats.md`, `docs/habitt_plus.md` and `docs/goal_check_in.md`; verify with `flutter analyze` and `flutter test`

## 9. Before release

Not covered by an automated test: the switch on the notification settings page itself (the rule behind it is), and notifications on a real device. Both belong to 9.2. The `arb-translate` skill wasn't available, so the 7 translations were written directly and need a look by someone who speaks them.

- [ ] 9.1 Check with the owner's real history that the driver, trends and results make sense; done when the owner agrees
- [ ] 9.2 Full check on an iPhone and an Android phone by the owner, with and without Plus, light and dark, including a nudge with the app closed
- [ ] 9.3 Follow the release checklist in `CLAUDE.md`: changelogs, website, README and store texts in every locale; check that `privacy.md` still fits

## Workflow follow-up

- After this change is built, write the proposal for syncing the focus, the nudge switches and the goal check-in's answers (design D6). `kWeeklyFocusEnabled` is turned on only once that is built.
- Archive `add-advanced-stats` and `goal-check-in` before archiving this change.
