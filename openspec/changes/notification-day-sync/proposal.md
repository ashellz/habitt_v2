## Why

Tapping a habit notification navigates to that habit's details page but never applies the notification's day to `HabitProvider.selectedDate`. If `selectedDate` is already pointing at some other day (from earlier main-page browsing), the details page shows and acts on the wrong day — including for a **today** notification, since the stale `selectedDate` isn't cleared either. Separately, a habit's tray notification for a given day isn't reliably dismissed when that habit gets completed for that day: today only works for daily habits, and any past-day completion (any schedule type) leaves a stale notification sitting in the tray.

## What Changes

- Notification tap handling sets `HabitProvider.selectedDate` to the notification's day before navigating, unconditionally — including when the details page for that habit is already on top of the stack and no navigation occurs.
- `LastWeekProgress` reacts to `selectedDate` changing (not just to `dataVersion` changes) by revealing/centering that day in the strip, using its existing reveal mechanism, so the strip is correctly positioned once the user returns to the main page.
- Completing a habit for any day (today or past, any schedule type) now unconditionally cancels/dismisses that habit's tray notification for that specific day, closing the gap where only same-day daily-habit completions were covered.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notification-interactions`: tapping a habit notification now syncs `selectedDate` to the notification's day (including the already-open-details no-op case), and habit completion (any day, any schedule type) now dismisses that day's tray notification for the habit, not just today's daily-habit case.
- `progress-strip-backfill`: the day strip now also recenters on an externally-driven `selectedDate` change (e.g. from a notification tap), in addition to the existing calendar-selection trigger.

## Impact

- `lib/services/notification_action_handler.dart` — apply `selectedDate` before the existing early-return/no-op navigation checks.
- `lib/providers/habit_provider.dart` — `_syncNotificationsOnCompletionChange` (or its callers) unconditionally cancels the day's notification on completion, for every schedule type and both past/today days.
- `lib/services/notification_service.dart` — reuse of existing `cancelHabitNotificationsForDay`; no new scheduling logic.
- `lib/widgets/main_page/last_week_progress.dart` — provider listener also tracks `selectedDate` and triggers `_revealDay` on change.
- No changes to `skipHabit` — it is legacy/deprecated and is intentionally excluded from the notification-dismissal behavior.
