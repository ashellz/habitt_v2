# Tasks — Expandable Month Calendar

## 1. Shared day-progress cache

- [x] 1.1 Add a per-day progress cache to `HabitProvider` (`Map<DateTime, double>` keyed by normalized date) with a fill method that calls `getThisWeekProgress` once per week and caches all seven returned days
- [x] 1.2 Wire invalidation: clear the cache on `dataVersion` change; recompute a single day (today / selected day) on same-version notifications, mirroring the strip's current listener logic
- [x] 1.3 Refactor `LastWeekProgress` to read from the shared cache (keep its previous-value map locally for arc animations), removing its private `getThisWeekProgress`-per-day calls, and verify collapsed strip behavior is unchanged

## 2. Reversed strip with chunked backfill

- [x] 2.1 Flip the strip's `ListView` to `reverse: true` (index 0 = newest day), reorder `_allDates` generation accordingly, and remove the post-layout jump-to-right-edge logic
- [x] 2.2 Re-verify and adjust right-edge detection, arrow-hint fade, edge gradients, and selected-date centering math for the reversed offsets
- [x] 2.3 Replace the 30-day cap with backfill state (oldest loaded date): on scroll within ~7 day-widths of the oldest item, append a 15-day chunk clamped at `dateJoined`, loading progress for new chunks via micro-batches into the shared cache
- [x] 2.4 Add a range-extension method (for calendar selection): extend loaded dates directly to a given older day plus buffer, then animate-scroll to center it

## 3. Month calendar widget

- [x] 3.1 Create `lib/widgets/main_page/month_progress_calendar.dart`: `TableCalendar` with `headerVisible: false`, Monday start, `availableGestures: horizontalSwipe`, fixed six-row height, and day cells rendering day number + `PartialArcPainter` with the strip's progress colors and disabled styles (outside month, before `dateJoined`, after today)
- [x] 3.2 Add the pill header (localized month/year label, back/forward chevrons) following `ConsistencyCalendar._calendarHeader`, with month paging clamped to `[dateJoined month, current month]` and disabled chevrons at the bounds
- [x] 3.3 Load the visible month's progress lazily from the shared cache on page change; expose an `onDaySelected` callback for selectable days only

## 4. Drag gesture and overlay transition

- [x] 4.1 Add a directional drag recognizer (custom `VerticalDragGestureRecognizer` that rejects upward-starting drags) and wrap the strip + new drag handle with it; verify horizontal strip scrolling, pill taps, and upward page-scroll still work
- [x] 4.2 Add the expansion `AnimationController` to `MainPage` with drag-delta updates and snap-open/closed on release (midpoint + fling velocity), plumbed down to the strip through `MainPageTopSection`
- [x] 4.3 Render the overlay in `MainPage`'s Stack below the confetti layer: scrim (`cp.greyText.darken().withValues(alpha: 0.3)`, tap to collapse) and top-anchored calendar card with height lerp + `ClipRect` reveal, strip fading out over t 0→0.3 and calendar fading in over t 0.3→1
- [x] 4.4 Implement collapse paths: handle drag-up when expanded and scrim tap; wire calendar day selection to `setSelectedDate` → auto-collapse → strip range-extension + animate-scroll to the selected day

## 5. Verification and polish

- [x] 5.1 `flutter analyze` and run existing tests; add/adjust unit tests for the shared progress cache invalidation behavior
- [ ] 5.2 Manual pass per specs: drag open/close from pills and handle, scrim tap, month swipe + chevron clamping, disabled future/pre-join days, old-day selection round-trip, backfill scroll with no visual jump, dark mode, and Android gesture feel
