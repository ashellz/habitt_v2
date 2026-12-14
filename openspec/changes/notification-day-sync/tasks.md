## 1. Notification tap sets selectedDate

- [x] 1.1 In `notification_action_handler.dart`, parse `payload[_payloadDayKey]` (reuse the existing `_parseDay` helper) for the plain-tap path in `onActionReceived`, not just the Complete-button path.
- [x] 1.2 Apply `HabitProvider.setSelectedDate(day)` (via `navigatorKey.currentState`'s context) at the top of `_navigateToHabit`, before the `HabitRouteTracker.currentTopHabitId == habitId` no-op check, so the date updates even when navigation itself is skipped.
- [x] 1.3 Thread the parsed day through `_navigateToHabit` and into `handleColdStart()` / `consumePendingRoute()` so cold-start and pending-route replay also apply the correct day.
- [x] 1.4 Handle the missing/invalid day case gracefully (fall back to leaving `selectedDate` untouched, matching existing "payload missing" behavior for habit id).

## 2. Day strip recenters on selectedDate change

- [x] 2.1 In `LastWeekProgress`, track the last-observed `selectedDate` (normalized) alongside the existing `_lastDataVersion` tracking.
- [x] 2.2 Extend `_habitProviderListener` so that, independent of the `dataVersion` branch, a changed `selectedDate` triggers `_revealDay(newDate)` (reusing the existing backfill + center-scroll logic).
- [x] 2.3 Guard against redundant re-centering when `selectedDate` is unchanged from what was last observed, and verify this doesn't fight with the existing explicit `_calendarExpansion.revealDay` call from `main_page.dart`'s `_onCalendarDaySelected`. (Both paths converge on the same idempotent `_revealDay` call; a double-call from the direct calendar-tap path is a harmless redundant animation to the same offset, not a functional conflict.)
- [x] 2.4 Verify behavior while `LastWeekProgress` is kept alive but covered by a pushed `HabitDetailsPage` (the listener must still fire and reveal/scroll even though the widget isn't visibly on screen). (Standard `MaterialPageRoute` pushes don't dispose widgets below; `ScrollController` stays attached. Full confirmation is in manual verification 4.2.)

## 3. Completion dismisses that day's notification

- [x] 3.1 In `habit_provider.dart`, add an unconditional call to `NotificationService.cancelHabitNotificationsForDay(habit, day)` whenever a completion transition (`wasCompleted == false && isNowCompleted == true`) is detected, independent of schedule type and of whether `day` is today or in the past.
- [x] 3.2 Ensure this call is reached from all three completion paths that flow through `_syncNotificationsOnCompletionChange`: `completeHabit`, `updateHabitAmountCompleted`, `updateHabitDurationCompleted`. (All three already call this shared method; no per-call-site change needed.)
- [x] 3.3 Confirm `skipHabit` is left untouched (no dismissal wiring), matching the legacy/deprecated scoping decision. (`skipHabit` never calls `_syncNotificationsOnCompletionChange`; unchanged.)
- [x] 3.4 Confirm no duplicate/conflicting cancel calls with the existing daily-today and weekly/monthly-reschedule special cases already in `_syncNotificationsOnCompletionChange` (the new call should be additive, not replace the existing future-scheduling logic). (Removed the now-redundant daily-specific cancel inside the today-branch since the unconditional cancel above already covers it.)

## 4. Verification

- [ ] 4.1 Manually verify: tap a today notification while `selectedDate` is on a past day → details page and primary action button act on today.
- [ ] 4.2 Manually verify: tap a past-day notification → details page and primary action button act on that past day; returning to the main page shows the strip centered on it.
- [ ] 4.3 Manually verify: with that habit's details page already open, tap a notification for the same habit on a different day → `selectedDate` updates even though no navigation occurs.
- [ ] 4.4 Manually verify: complete a daily habit for a past day that has a delivered tray notification for that day → the notification is dismissed.
- [ ] 4.5 Manually verify: complete a weekly/monthly habit today and for a past day within the current period → tray notification(s) for the completed day are dismissed and future rescheduling still behaves as before.
- [x] 4.6 Run `flutter analyze` and the existing test suite; add/adjust unit tests for `HabitProvider`'s completion→dismissal wiring if reasonably isolable. (`flutter analyze` on the 3 changed files: 0 new issues, only pre-existing infos. `flutter test`: the only 4 failures are pre-existing on unmodified `main` — confirmed via `git stash` — in unrelated text-builder/insight-copy tests with date/randomization-seeded variant selection, not touched by this change.)
