## 1. Dedup store

- [x] 1.1 Create a `SharedPreferences`-backed helper for the two keys `celebratedPerfectStreak` (int) and `streakDialogShownDate` (date string, `yyyy-MM-dd`), with read/write methods
- [x] 1.2 Add a `dateKey(DateTime)` normalizer (date-only, matching the insight flow's `yyyy-MM-dd` format) for the once-per-day comparison
- [x] 1.3 Implement first-run/post-restore seeding: when `celebratedPerfectStreak` is unset, seed it to the current streak without showing the dialog

## 2. Preference toggle

- [x] 2.1 Add `showStreakCelebration` to `PreferencesProvider` (default ON via `?? true`, `SharedPreferences`-backed, getter + setter), following the `showUploadActivity` pattern
- [x] 2.2 Add a "Streak celebration" `NewDefaultSwitch` row to `preferences_settings.dart` (optional short desc); add the label/desc ARB keys at the bottom of the files
- [x] 2.3 Have the evaluator check `showStreakCelebration` FIRST and return immediately when OFF, before forcing the refresh or touching dedup state

## 3. Trigger evaluator

- [x] 3.1 Create a `PerfectStreakCelebration` evaluator that takes the current streak and decides whether to show: `streak >= 1 && streak > celebratedPerfectStreak && shownDate != today`
- [x] 3.2 Force `StatsProvider.refreshPerfectStreak()` and read `perfectDaysStreak` immediately before evaluating (never use the queued/stale value)
- [x] 3.3 On a positive decision, write `streakDialogShownDate = today` and `celebratedPerfectStreak = streak` BEFORE presenting the dialog
- [x] 3.4 Guard with `mounted`/context checks and ensure only one startup surface presents at a time (don't collide with the sync overlay, backup notification, or insight sheet)

## 4. Celebration dialog UI

- [x] 4.1 Add an optional top-right close button to `NewDefaultDialog` (rendered with `NewCircleButton` + `close.svg`, opt-in via `showCloseButton`/`onClose`, defaults off so existing dialogs are unchanged)
- [x] 4.2 Build the celebration dialog in the dialogs folder, presented via `showDialogSheet` + `NewDefaultDialog` (title "Great progress", desc "You're building real consistency", primary "Keep going", `showSecondaryButton: false`, close button on)
- [x] 4.3 Build the centered fire visual in the `child` slot: `streak.svg` (new-svg folder) over a `cp.orange` radial glow, with the "N days" pill beneath; use `ColorProvider` oranges (`leftOrangeGraident`/`rightOrangeGradient`/`orange`)
- [x] 4.4 Build a non-interactive 7-day strip widget (modeled on `WeekdaySelector` layout, no `GestureDetector`): today centered, 3 days either side, day-of-month numbers, reusing `StreakCalendar` cell colors (`orange300`/`orange200`/`disabled`) and `orange100` connectors; future days disabled
- [x] 4.5 Feed the strip from `StatsProvider.getDayCompletionStatuses(hp)` + `getAllDaysProgress(hp)`, sliced to the 7-day window
- [x] 4.6 Pass the current streak into the dialog; pluralize day/days using existing localization keys
- [x] 4.7 Add any new localized strings at the bottom of the ARB files (no reordering)

## 5. Ordering with the insight sheet

- [x] 5.1 Add a shared gate (e.g. `streakCelebrationPendingOrActive` on `StateProvider`): streak flow sets it true while evaluating/showing, clears it on dismiss in a `finally`/`whenComplete`
- [x] 5.2 Add a single early-return in `InsightSheetFlow._evaluateAndMaybeShowInsight` to defer while the gate is set (no other insight-flow changes)

## 6. Hook points

- [x] 6.1 Hook the evaluator into `home_page.dart` `initState` post-frame callback, after `updateLastOpenedDate`
- [x] 6.2 Hook the evaluator into `didChangeAppLifecycleState(resumed)` post-frame callback
- [x] 6.3 Hook the evaluator into the past-day completion path (after `_refreshPerfectStreakForDayIfNeeded` in `habit_provider.dart`) so back-filling a missed day celebrates in the same session

## 7. Yesterday anchor & animated reveal

- [x] 7.0 Add a "yesterday is perfect" guard to the evaluator: show only when `getDayCompletionStatuses(hp)[today − 1] == DayCompletionStatus.perfect` (reuse the already-computed `dayStatuses`); closes the silent-older-increase-then-restart leak
- [x] 7.1 Narrow the past-day hooks in `habit_provider.dart` to fire `_maybeCelebratePastDayStreak` only when `daySimple == today − 1` (yesterday); completing older days must not trigger the dialog
- [x] 7.2 Recenter the strip hero on yesterday (`today − 1`); give the hero a solid `orange300` fill, keep other perfect days as the `orange200` ring
- [x] 7.3 Make the strip a `StatefulWidget` with one `AnimationController`; refactor cells from `Expanded` to fixed widths inside a `ClipRect`, sized responsively from screen width and capped for tablets/foldables
- [x] 7.4 Initial state centered one day back (hero just right of center, unlit/ring on the pre-slide center); slide left one cell on an ease-in-out curve so the hero lands center
- [x] 7.5 During the slide: grow the hero's solid fill as a circle from center (ClipOval + scale or radial CustomPaint), fade in the hero's connector(s), and increment the pill count `n−1 → n`
- [x] 7.6 Haptics: fire `HapticFeedback.selectionClick()` per fixed slide-distance step (the `amount_wheel.dart` pattern) so the cadence ramps slow → fast → slow; tune step for ~12–18 ticks
- [x] 7.7 Reduce motion: when `MediaQuery.disableAnimationsOf` is true, render the final state directly with no slide/haptic ramp
- [x] 7.8 Start the animation after the bottom sheet finishes opening (short post-open delay / first settled frame)

## 8. Verification

- [ ] 8.1 Verify: complete all habits today → no dialog today; reopen tomorrow → dialog shows once
- [ ] 8.2 Verify: back-fill **yesterday** so streak increases → dialog shows in the same session; completing an **older** day shows nothing
- [ ] 8.3 Verify the 23/24/25-then-26 sequence (today=27): dialog appears only when the 26th is completed
- [ ] 8.3b Verify the leak fix: silently raise the streak by completing an older day (no dialog), restart with yesterday NOT perfect → dialog does not show; with yesterday perfect → shows once
- [ ] 8.4 Verify once-per-day gate: after showing, resume/relaunch same day → no repeat; background while dialog open → no duplicate on resume
- [ ] 8.5 Verify increase-only: force a streak drop (delete/edit a day) → no celebration; verify streak = 1 shows the dialog
- [ ] 8.6 Verify toggle: default ON shows the dialog; turning it OFF suppresses it entirely; re-enabling shows exactly one celebration for the current value (no backlog)
- [ ] 8.7 Verify ordering: when both qualify, streak dialog shows first and the insight sheet never overlaps it (and appears after dismissal if still valid)
- [ ] 8.8 Verify the strip centers on yesterday (solid hero), run-based connectors are correct (a non-perfect bridged day still connects), and existing dialogs are visually unchanged by the optional close button
- [ ] 8.9 Verify the animation: starts one day back, slides, grows the hero fill, fades connectors, ticks the pill count, with the slow→fast→slow haptic ramp; reduce-motion shows the final state instantly; sizing looks right on phone + tablet
- [ ] 8.10 Verify no backup/delta upload is triggered by the dedup writes and insight dedup/recommendation logic is unchanged
- [x] 8.11 Run `flutter analyze` and `flutter test`
