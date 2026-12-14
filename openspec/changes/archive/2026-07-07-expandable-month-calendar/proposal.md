# Expandable Month Calendar

## Why

The main page's day strip (`LastWeekProgress`) only shows the last 30 days in a horizontal scroll, so reviewing or selecting an older day is slow and there is no month-level overview of progress. Users should be able to pull the strip down into a full month calendar — matching the app's existing calendar visuals — to scan progress at a glance and jump to any past day.

## What Changes

- Add a drag handle below the day strip on the main page; dragging down (from the handle or anywhere on the strip's day pills) expands the strip into a month calendar overlay.
- New month calendar overlay: covers the top section (greeting included), dims the content behind it with the app-standard barrier color, shows one month of day cells with the same day-number + progress-arc visuals as the strip, and supports horizontal swipe (and header chevrons) to change months. Month range is clamped between the `dateJoined` month and the current month.
- Tapping a selectable day in the overlay selects it (`HabitProvider.setSelectedDate`), auto-collapses the overlay, and scrolls the strip to the selected day.
- The strip becomes backward-extensible: instead of a hard 30-day cap, older days load in chunks as the user scrolls left, down to `dateJoined`. The strip's `ListView` is reversed so appending older days never shifts the visible scroll position.
- Day-progress computation is deduplicated: a shared in-memory per-day progress cache (invalidated via `HabitProvider.dataVersion`) replaces the strip's private cache, and progress is computed once per week instead of once per day (the current code computes a full week and discards 6 of the 7 results).
- Vertical drag-down on the strip is claimed only for downward drags; upward drags continue to scroll the main page.

## Capabilities

### New Capabilities

- `month-calendar-overlay`: Drag-expandable month calendar overlay on the main page — open/close gestures, month navigation, day-cell rendering with progress arcs, day selection with auto-collapse, and selectable-day rules.
- `progress-strip-backfill`: Backward chunked loading of older days in the main-page day strip, including the load trigger, chunk size, `dateJoined` lower bound, and scroll-to-selected-day behavior after calendar selection.

### Modified Capabilities

<!-- none — no existing specs cover the main-page strip or calendars -->

## Impact

- **Widgets:** `lib/widgets/main_page/last_week_progress.dart` (reversed list, backfill, drag claim, shared cache), new `lib/widgets/main_page/month_progress_calendar.dart` (TableCalendar-based month view), `lib/pages/main_pages/main_page.dart` (hosts overlay + scrim in its Stack, owns expansion controller).
- **Providers:** `lib/providers/habit_provider.dart` gains a shared per-day progress cache keyed by normalized date, invalidated on `dataVersion` change.
- **Dependencies:** no new dependencies — reuses `table_calendar` (already `^3.2.0`, used by `consistency_calendar.dart` and others).
- **Localization:** no new strings expected (month label and day-of-week labels come from `intl`/`DateFormat`, as in the consistency calendar).
