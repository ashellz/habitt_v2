## Context

`HabitProvider.selectedDate` is a single global value that already drives a "past-day mode" across the whole main page (habit list, progress rings, the primary action button's completion target) whenever it's set away from today — see `main_page.dart`'s `_onCalendarDaySelected`, which calls `setSelectedDate(day)` then `_calendarExpansion.revealDay(day)` to keep the day strip in sync. `HabitDetailsPage` and `HabitPrimaryActionButton` piggyback on this same global value rather than taking a day parameter of their own.

Notification taps currently bypass this entirely. `NotificationActionHandler._navigateToHabit(habitId)` (in `notification_action_handler.dart`) only ever uses `habit_id` from the payload; the day (`habit_day`, already present in the payload and used by the Complete-button path) is discarded on a plain tap. `HabitRouteTracker` also makes `_navigateToHabit` a no-op when that habit's details page is already the top route, which matters because whatever fix is applied must not be skipped by that early return.

Separately, notification IDs are fully deterministic — `NotificationService._getHabitNotificationId(habitId, slotId, day)` — and `AwesomeNotifications().cancel(id)` is documented to cancel a pending schedule *and* dismiss it immediately if already delivered. `cancelHabitNotificationsForDay(habit, day)` already wraps this per-day, per-habit, but today it's only invoked for daily habits completed on today's date (inside `_syncNotificationsOnCompletionChange`); other schedule types and past-day completions don't reliably clear the tray.

## Goals / Non-Goals

**Goals:**
- A habit notification tap (today or past day) makes the details page and its primary action button operate on that exact day, regardless of what `selectedDate` was before the tap.
- The day strip (`LastWeekProgress`) ends up centered on the notification's day once the user returns to the main page, reusing the existing reveal/backfill mechanism rather than building a new one.
- Completing a habit for any day, any schedule type, dismisses that day's tray notification for that habit, closing the gap that today only covers "daily habit, today."

**Non-Goals:**
- No page-scoped/local day concept for `HabitDetailsPage` — `selectedDate` stays global, consistent with how the rest of the app already works.
- No change to `skipHabit` — it's legacy and intentionally excluded from the notification-dismissal behavior.
- No change to the Complete-button path's existing dismissal behavior (`PendingCompletionQueue` + its own cancel-on-enqueue) beyond what naturally falls out of routing real completions through the same `_syncNotificationsOnCompletionChange` call.

## Decisions

**1. Keep `selectedDate` global rather than introducing a page-scoped day.**
The main page already has a fully-built "viewing a past day" mode driven by this single global value (see `_onCalendarDaySelected`). Introducing a page-scoped day for `HabitDetailsPage` would require threading an explicit day parameter through `completeHabit`, `updateHabitAmountCompleted`, and `updateHabitDurationCompleted` — all of which currently derive their target day from `selectedDate ?? today` — and updating every call site that relies on that. Reusing the global value is both consistent with the app's existing mental model (tapping a day pill already does this) and far lower-risk.

**2. Set `selectedDate` unconditionally at the top of `_navigateToHabit`, before the `HabitRouteTracker` no-op check.**
If the day is only applied inside the push/replace branches, tapping a *different day's* notification while that habit's details page is already open would hit the `currentTopHabitId == habitId` early return and silently do nothing — reproducing the same bug under a slightly different trigger. Applying `setSelectedDate` first, then running the existing navigation-resolution logic unchanged, closes this without special-casing the no-op branch.

**3. Recenter the day strip via the existing `HabitProvider` listener in `LastWeekProgress`, not a new cross-widget bridge.**
`LastWeekProgress` keeps itself alive (`AutomaticKeepAliveClientMixin`) and already holds a live listener on `HabitProvider` even while covered by a pushed route (its `_habitProviderListener`). Extending that listener to notice a `selectedDate` change and call the widget's existing `_revealDay(newDate)` — the same method `CalendarExpansionController.revealDay` already drives for calendar-day selection — means the strip is centered by the time the user returns to the main page, with no new controller, no static singleton, and no risk of missing the update if `MainPage` itself isn't mounted yet.
- Alternative considered: a static bridge (similar to `MainTabController`/`HabitRouteTracker`) that the notification handler calls directly to trigger `revealDay` at tap time. Rejected — it duplicates state the provider already exposes (`selectedDate`) and adds another cross-cutting static holder for something a `notifyListeners()` subscriber can already observe.

**4. Cancel the day's notification unconditionally on any true completion transition, independent of the existing period-based reschedule logic.**
`_syncNotificationsOnCompletionChange` already contains involved logic for *future* schedule correctness (weekly/monthly period counters affecting which future days need reminders). That logic is orthogonal to "dismiss the tray entry for the day just completed." Rather than extending the today/daily special case or the past-day period-affecting branches, add one unconditional step — call `NotificationService.cancelHabitNotificationsForDay(habit, day)` whenever `wasCompleted` flips false→true for that day — regardless of schedule type or whether `day` is today or in the past. This is safe because notification IDs are deterministic and `cancel()` on an id with no pending/displayed notification is a documented no-op.
- Alternative considered: extend each of the existing schedule-type/today-vs-past branches individually to also cancel the specific day. Rejected as more error-prone (multiple call sites to keep in sync) for the same outcome as one unconditional call.

**5. No dismissal wiring for `skipHabit`.**
Confirmed with the user this path is legacy/deprecated; scope is completion-only.

## Risks / Trade-offs

- [Risk] Calling `cancelHabitNotificationsForDay` unconditionally on every completion adds a platform call (`AwesomeNotifications().cancel` per notification slot) to the completion path even when no notification was ever scheduled for that day. → Mitigation: the call is a no-op when the id doesn't exist; the existing per-day loop is already bounded by `habit.notificationTimes.length` (small), so the added cost is negligible and mirrors calls already made elsewhere in the same method.
- [Risk] Extending `_habitProviderListener` in `LastWeekProgress` to also react to `selectedDate` changes could cause an extra `_revealDay` call when the user taps a day pill directly (which already calls `revealDay` explicitly via `main_page.dart`), potentially double-triggering the scroll animation. → Mitigation: `_revealDay`/`_scrollToDate` are idempotent — re-centering on an already-centered day is a no-op animation; confirm this holds during implementation and skip the provider-driven reveal if the date hasn't actually changed since the last one observed.
- [Risk] Setting `selectedDate` unconditionally on every notification tap (including retapping the same day's notification) will re-run `setSelectedDate`'s entrance/exit streak-animation epoch logic. → Mitigation: `setSelectedDate` already guards its animation triggers on an actual today ⇄ non-today transition, so redundant calls with the same effective date are already safe.

## Migration Plan

No data migration. This is behavior-only; ship as a normal update. No rollback concerns beyond reverting the change if the recenter or dismissal behavior misfires.

## Open Questions

None outstanding — scope, ordering, and the skip-habit exclusion were confirmed with the user during exploration.
