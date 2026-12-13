# Design — Expandable Month Calendar

## Context

The main page ([main_page.dart](../../../lib/pages/main_pages/main_page.dart)) renders a vertical `ListView` containing `MainPageTopSection` (greeting + `LastWeekProgress` strip + streak) above the habit list. The strip ([last_week_progress.dart](../../../lib/widgets/main_page/last_week_progress.dart)) is a horizontal `ListView.separated` of stadium-shaped day pills (45×79) showing weekday, day number, and a `PartialArcPainter` progress arc. It hard-caps at 30 past days plus future fill days to the end of the current week, initial-scrolls to the right edge, and keeps a private `_progressValuesByDate` cache fed by `getThisWeekProgress(anchorDate: day)` per day.

`table_calendar ^3.2.0` is already a dependency, used by [consistency_calendar.dart](../../../lib/widgets/stats/consistency_calendar.dart) (custom pill header, `headerVisible: false`, `calendarBuilders` day cells, `availableGestures: horizontalSwipe`, month clamping) — the proven pattern this change reuses.

## Goals / Non-Goals

**Goals:**
- Drag the strip down into a month calendar overlay; drag/tap-outside to collapse.
- Month view uses the same day visuals (number + progress arc) and header style as existing calendars.
- Selecting a day in the overlay selects it app-wide, collapses the overlay, and scrolls the strip to it.
- Strip loads older days in chunks down to `dateJoined` (no more hard 30-day cap).
- Deduplicate day-progress computation via a shared in-memory cache.

**Non-Goals:**
- No persistent (Hive/prefs) progress cache — computation is RAM-bound and sub-millisecond per month; the invalidation surface (retroactive edits, habit deletion, backup restore, iCloud sync, day hydration) makes persisted values a correctness liability with no measured need. Revisit only if profiling shows jank.
- No future-month navigation and no selection of future days or days before `dateJoined`.
- No changes to the collapsed strip's visual design.
- No changes to stats-page calendars.

## Decisions

### 1. `table_calendar` for the month view only — not its week↔month format switching

The collapsed state is a custom horizontally scrollable multi-week strip, not a calendar "week format", so `TableCalendar`'s built-in format animation cannot produce it. Instead: two widgets (existing strip + new `MonthProgressCalendar`) cross-faded by a drag-driven transition. The month view uses `TableCalendar` with `headerVisible: false`, a pill header with chevrons (same structure as `ConsistencyCalendar._calendarHeader`), `availableGestures: AvailableGestures.horizontalSwipe`, `startingDayOfWeek: monday`, and `calendarBuilders` rendering day number + `PartialArcPainter`. Month paging clamped to `[dateJoined month, current month]` like the consistency calendar.

*Alternative considered:* fully custom month grid — rejected; re-solves month paging, swipe physics, outside-day math, and locale day-of-week labels for zero visual gain since `dayBuilder` already gives full cell control.

### 2. Overlay panel hosted in `MainPage`, not in-flow expansion

Expanded state covers the greeting and dims the habit list (which stays live behind), so it cannot live inside `LastWeekProgress`. `MainPage` owns an expansion `AnimationController` (0 = collapsed, 1 = expanded) and renders, as top Stack children: a scrim (`cp.greyText.darken().withValues(alpha: 0.3)` — the app-standard barrier color; tap collapses) and the calendar card anchored to the top of the screen. Drag gestures on the strip/handle report deltas to this controller (callback or a small controller object passed down through `MainPageTopSection`). During the transition the strip fades out early (t ≈ 0→0.3), the calendar card fades/reveals in (t ≈ 0.3→1) with its height lerped and content clipped (`ClipRect`). On release, snap open/closed using fling velocity, else nearest end.

### 3. Downward-only vertical drag claim on the strip

The strip sits inside the page's vertical `ListView`; claiming all vertical drags would break upward page-scrolls that start on a day pill. Use a `RawGestureDetector` with a custom `VerticalDragGestureRecognizer` subclass that rejects itself when the initial drag direction is upward, letting the page scroll win. Downward drags anywhere on the strip (pills included) and on the handle drive expansion. Horizontal drags keep scrolling the strip; taps keep selecting days (gesture arena separates these without special handling). Collapse: handle drag-up (the handle claims both directions when expanded) or scrim tap.

### 4. Reversed strip list with chunked backfill

Flip the strip's `ListView` to `reverse: true` so index 0 = newest day (right edge). Appending older days at higher indices never shifts existing scroll offsets — no jump under the finger — and the initial post-layout `jumpTo(maxScrollExtent)` dance becomes unnecessary (a reversed list starts at offset 0 = right edge). The right-edge fade/arrow logic inverts to `offset <= threshold`.

Backfill: start with 30 past days (current behavior); when the scroll position comes within ~7 day-widths of the oldest loaded day, append a 15-day chunk, hard-stopped at `dateJoined`. Progress for new chunks loads via the existing micro-batch pattern into the shared cache. When the calendar selects a day older than what's loaded, extend the date range directly to that day plus a small buffer (no chunk-walking), then animate-scroll the strip to center it after collapse.

*Alternative considered:* keeping the forward list and compensating scroll offset after prepend — rejected as janky and racy with ballistic scrolls.

### 5. Shared per-day progress cache in `HabitProvider` + per-week computation

Hoist the strip's private progress memo into `HabitProvider` (or a small helper owned by it): `Map<DateTime, double>` keyed by normalized date. Invalidation: clear wholesale on `dataVersion` bump; targeted single-day update for same-version changes (today / selected day), mirroring the strip's existing listener logic. Fix the 7× waste: `getThisWeekProgress(anchorDate:)` computes a full week per call, so consumers request per-week (one call per week-row) and cache all 7 returned days, instead of one call per day. Strip and month calendar both read this cache; the month view loads its visible month lazily on page change (6 week-calls per month, cached thereafter).

### 6. File layout

Per project widget conventions: new `lib/widgets/main_page/month_progress_calendar.dart` (month view, own file — complex widget), the drag handle and directional recognizer either inline in `last_week_progress.dart` if trivial or in `lib/widgets/main_page/` as small files if they grow past ~40 lines. Day-cell arc visuals shared with the strip rather than duplicated (extract the arc painter usage where practical; `PartialArcPainter` itself already lives in `last_week_progress.dart` and can be exported from there or moved alongside the shared cell).

## Risks / Trade-offs

- [Gesture conflict: downward drag vs. page over-scroll] → Downward-only recognizer plus the page using `ClampingScrollPhysics` at offset 0 means a downward drag on the strip was a no-op before; claiming it loses nothing. Verify on Android where clamping glow differs.
- [Reversing the ListView touches initial-scroll, edge-fade, and arrow-hint logic] → These simplify rather than grow (offset 0 = right edge), but each behavior (initial position, selected-date centering, right-arrow hint) needs manual re-verification after the flip.
- [`TableCalendar` height varies 5 vs 6 week rows during the reveal animation] → Fix the card's expanded height for 6 rows (or use `sixWeekMonthsEnforced`/fixed `rowHeight`) so the drag maps to a stable height and months don't resize the card while swiping.
- [Cache hoist changes strip's update path] → Keep the same `dataVersion` + targeted-day listener semantics, just relocated; strip behavior must remain pixel-identical when collapsed.
- [Selecting a very old day loads a large date range into the strip] → Range extension is dates-only (cheap); progress micro-batches fill in lazily, and `ListView` virtualizes cells, so memory/CPU stay bounded.
- [Overlay + scrim ordering vs. confetti widget in `MainPage` Stack] → Place scrim/calendar below the confetti layer so celebrations still render on top; confetti is `IgnorePointer` so no gesture interference.

## Open Questions

- Exact expanded card height / corner treatment and whether the perfect-days streak row stays visible beneath the handle while expanded (mockup suggests fully covered) — resolve visually during implementation.
- Whether drag-up on the expanded calendar body (not just the handle) should collapse; current decision is handle-only + scrim tap, revisit after feel-testing since the calendar claims horizontal swipes only.
