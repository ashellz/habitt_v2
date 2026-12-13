## Context

The perfect-days streak is computed in `lib/providers/stats_provider.dart` (`refreshPerfectStreak()` → `computeCurrentStreak()`), derived from the synced `days` Hive box and **excludes today** (`_streakDaysExcludingToday()`). Because today is excluded, completing all of today's habits never bumps the displayed streak until the day rolls over — exactly the desired behavior for a "you built another perfect day" celebration.

Two existing facts shape the design:
1. At app launch/resume, the streak is only *queued* for refresh (`addShouldRefresh(StatsType.perfectDaysStreak)` in `home_page.dart`); the actual recompute happens lazily when something reads it (e.g. opening the Stats tab). Reading the value at startup can therefore return a stale `-1`/old number.
2. The habit-strength insight sheets (`lib/util/insight_sheet_flow.dart`) already dedup "shown today" via local `SharedPreferences` keyed by date, and sync only the "Later" snooze (which lives on the `Habit` model). This change deliberately mirrors the *local* dedup pattern and touches none of that flow.

## Goals / Non-Goals

**Goals:**
- Celebrate the perfect-days streak when it increases to a value not yet celebrated, at most once per day, on every increment including 1.
- Make the trigger robust against the stale-value timing issue at launch/resume.
- Catch the back-filled-past-day case in the same session.
- Keep all dedup state local; no backup/sync or insight changes.

**Non-Goals:**
- Cross-device dedup of the celebration (a rare duplicate "great job" on a second device is acceptable; the streak number itself is always correct because `days` is synced).
- Milestone-only celebration or any minimum threshold above 1.
- Any change to the streak calculation, the perfect-days widget, the backup/delta system, or the insight sheet's dedup/recommendation logic. The **only** intentional touch to `insight_sheet_flow.dart` is a single coordination guard so the streak dialog can take precedence (see Decisions); its "shown today" / snooze / candidate-selection logic is untouched.

## Decisions

**Decision: Two-key local dedup (`celebratedPerfectStreak` int + `streakDialogShownDate` date).**
Using a celebrated *value* rather than a date-only gate handles the cases a date alone cannot: a streak that drops (no false celebration of a lower number), a same-day second bump from back-filling, and a restored backup recomputing to an already-celebrated value. The date key enforces the once-per-day cap.
- *Alternative considered:* date-only "shown today". Rejected — fires for decreases and can't distinguish a genuinely new high.

**Decision: Force `refreshPerfectStreak()` before reading at launch/resume.**
The trigger evaluator calls `statsProvider.refreshPerfectStreak()` (or forces `refreshStats`) and reads `perfectDaysStreak` immediately after, so the decision uses a fresh value rather than the queued/stale one.
- *Alternative considered:* rely on the existing `addShouldRefresh` queue. Rejected — recompute is lazy and may not have run when the trigger evaluates.

**Decision: Three hook points.** `home_page.initState` post-frame callback (after `updateLastOpenedDate`), `didChangeAppLifecycleState(resumed)` post-frame callback, and the past-day completion path (`_refreshPerfectStreakForDayIfNeeded` / its callers in `habit_provider.dart`). Launch + resume cover the "rolled into a new day" case; the past-day hook covers back-filling.

**Decision: Write dedup state before presenting the dialog.** `streakDialogShownDate` and `celebratedPerfectStreak` are persisted at the moment the decision to show is made, before `showDialog`, so backgrounding mid-dialog cannot double-fire on the next resume.

**Decision: First-run / post-restore seeding.** On first evaluation where `celebratedPerfectStreak` has never been set, seed it to the current streak **without** showing the dialog, so a fresh install that restores a large existing streak does not immediately fire a celebration for a streak the user has been building for weeks. (Equivalent to treating an unset value as "already caught up".)
- *Alternative considered:* default unset to 0 and celebrate on first open. Rejected — would fire a misleading "new streak" dialog for a long-standing streak after a restore.

**Decision: "Streak celebration" preference toggle, checked first.**
Add a `showStreakCelebration` bool to `PreferencesProvider` (default ON, backed by `SharedPreferences`, with getter + setter) and a `NewDefaultSwitch` row in `preferences_settings.dart`, following the existing `showUploadActivity` pattern (label, optional desc). The evaluator checks this toggle **first** — before forcing the streak refresh or touching dedup state — and returns immediately when OFF. Short-circuiting before the dedup writes means re-enabling later shows exactly one celebration for the current value (gated by the normal increase-only + once-per-day rules), not a backlog.
- *Alternative considered:* keep updating dedup state while OFF. Rejected — adds complexity for no benefit; the increase-only rule already prevents a flood on re-enable.

**Decision: Streak dialog takes precedence over the insight sheet; they never overlap.**
Both surfaces are modal bottom sheets (`showDialogSheet`), so two open at once would stack — unacceptable. They are triggered from different places (streak: `home_page` init/resume + past-day completion; insight: `main_page` via `InsightSheetFlow.scheduleInsightEvaluation`). Coordinate via a single shared gate (a flag on `StateProvider`, e.g. `streakCelebrationPendingOrActive`):
- The streak flow sets the gate **true** the moment it decides to show (and while evaluating at launch/resume), and clears it when the dialog is dismissed.
- `InsightSheetFlow._evaluateAndMaybeShowInsight` gains one early-return: skip while the gate is set. Its existing 450ms debounce already gives the synchronous streak decision a head start; the gate makes "streak first, no overlap" deterministic rather than timing-dependent.
- *Alternatives considered:* (a) rely on the insight debounce alone — rejected, racy; (b) a generic global "modal sheet open" stack/coordinator — heavier than needed for two surfaces.

**Decision: Reuse `showDialogSheet` + `NewDefaultDialog`, with an optional close button.**
The celebration is presented exactly like other dialogs: `showDialogSheet(context, (_) => NewDefaultDialog(...))`. Map the mockup onto its existing slots — `title` = "Great progress", `desc` = "You're building real consistency", `primaryButtonLabel` = "Keep going", `showSecondaryButton: false`, and the custom fire + day-strip content in the `child` slot. `NewDefaultDialog` has no corner-X today, so add an **optional** top-right close button to it (rendered with `NewCircleButton`, `close.svg`, triggered via `onClose`/`showCloseButton`). This keeps it reusable for other dialogs and avoids a bespoke dialog shell. Match existing type styles (title 22/w500, desc 16 on `greyText`) from `NewDefaultDialog`.
- *Alternative considered:* a fully custom dialog widget. Rejected — diverges from "just like all other dialogs" and duplicates container/button styling.

**Decision: Fire visual = `streak.svg` with the orange radial glow.** Center the `assets/images/new-svg/streak.svg` fire over a `RadialGradient` of `cp.orange` (as in `new_perfect_days_streak.dart`), with the "N days" pill beneath it. Streak/gradient colors come from `ColorProvider` (`leftOrangeGraident`, `rightOrangeGradient`, `orange`, `orange100/200/300`).

**Decision: Day strip = non-interactive 7-day window centered on today.** Build a new presentational widget (in the dialogs folder) modeled on `WeekdaySelector`'s layout but with no `GestureDetector`/toggle. It renders 7 cells — today in the middle, three days either side — showing each day's day-of-month number. Per-cell fill/border colors and the inter-cell connectors reuse `StreakCalendar`'s logic: perfect-today → `orange300` fill; perfect-past → `orange200` border ring; partial → `disabled` border; connectors between adjacent perfect days → `orange100`; future days → disabled styling. Data comes from the same providers the calendar uses: `StatsProvider.getDayCompletionStatuses(hp)` and `getAllDaysProgress(hp)`, sliced to the 7-day window.
- *Alternative considered:* reuse `StreakCalendar` directly. Rejected — it's a full month `TableCalendar` with caching/shimmer/paging, far heavier than a fixed 7-cell strip.

**Decision: Guard every show on "yesterday is perfect".**
Because the dialog always anchors on yesterday, the evaluator adds one condition to the gate: show only when `getDayCompletionStatuses(hp)[today − 1] == DayCompletionStatus.perfect`. Without it, a streak that rose silently from completing an *older* day (which deliberately doesn't celebrate) would later satisfy `streak > celebrated` on app launch/resume and pop the dialog anchored on a non-perfect yesterday — wrong trigger and a hero cell with no fill. The guard ties the celebration to yesterday genuinely being earned and keeps the hero valid. A tolerated-miss yesterday is therefore also (correctly) not celebrated. The benign remainder — yesterday perfect *and* an older silent bump — simply shows the current (correct) number once.
- *Note:* `dayStatuses` is already computed in the evaluator for the strip; the guard reuses it (read it before the show decision).

**Decision: The anchor is always yesterday; back-fill triggers only for yesterday.**
The dialog celebrates exactly one day — yesterday (`today − 1`) — in every path. On rollover this is automatic (today is excluded from the streak, so the only way the count rises at rollover is yesterday having become perfect). For back-fill, the past-day hooks in `habit_provider` are narrowed to fire **only when `daySimple == today − 1`**; completing any older day does not trigger the dialog (it would not fit the "a day just ticked over" animation, and the hero must be the most recent day). The celebrated streak number shown is always the freshly recomputed current streak. Because the anchor is fixed, no anchor day needs to be threaded through the dialog — the strip derives it from `today`.
- *Consequence:* completing an older day can raise the streak without celebrating it; the next yesterday-driven trigger then shows the current (higher) number once. Acceptable — older-day edits are intentionally silent.
- *Alternative considered:* celebrate whatever day triggered the increase. Rejected per product decision — the slide/grow choreography only reads as "a new day arrived" for yesterday.

**Decision: Strip hero = solid fill; animate the tick-up; drive haptics off slide distance.**
The strip becomes a small `StatefulWidget` owning one `AnimationController`. Choreography (motion enabled):
1. Render fixed-width cells inside a `ClipRect`; start translated so the window is centered one day back (hero just right of center, unlit — normal ring on the initial center day).
2. Slide left by one cell-width on an **ease-in-out** curve so the hero lands center.
3. Concurrently: grow the hero's solid `orange300` fill as a circle from the center out (`ClipOval` + scale, or a radial `CustomPaint`); fade in the hero's connector(s); increment the pill count `n−1 → n`.
4. **Haptics:** fire `HapticFeedback.selectionClick()` every time the slide crosses a fixed distance step — exactly the `amount_wheel.dart` pattern (tick per `_stepSize` of travel). Because ease-in-out velocity is bell-shaped, equal-distance ticks bunch in the middle → slow → fast → slow for free, perfectly synced to the motion (tune step size for ~12–18 ticks).
- The hero's solid fill is intentionally distinct from `StreakCalendar` (where only *today* is solid-filled). In the dialog the hero is yesterday and gets the solid treatment; the pre-slide center day keeps the ring.
- **Reduce motion:** when `MediaQuery.disableAnimationsOf(context)` is true, skip the slide + grow + haptic ramp and render the final state directly (optionally one `selectionClick`). Mirrors `swipe_up_to_dismiss.dart`.
- **Responsive sizing:** derive the day-circle size from screen width, clamped to a sensible max so it doesn't balloon on tablets/foldables. Fixed widths (not `Expanded`) are required for a clean clipped slide.

## Risks / Trade-offs

- **Rare cross-device duplicate celebration** → Accepted by design (local-only dedup). The streak number is always correct because `days` is synced; only the "already congratulated" bookkeeping can diverge, and a repeated positive message is low-harm.
- **Stale value at startup** → Mitigated by forcing the recompute before reading.
- **Double evaluation from init + resume firing close together** → Mitigated by the once-per-day date gate plus writing the date before showing.
- **Dialog colliding with other startup UI** (sync overlay, backup notifications, insight sheet) → Evaluate after the existing post-frame startup work and guard with `mounted`/context checks; only one of these should present at a time. Keep the celebration check after `updateLastOpenedDate` so the streak reflects the day rollover. The insight overlap specifically is handled by the shared gate.
- **Modifying the shared `NewDefaultDialog`** (adding the optional close button) touches a widget used by every dialog → Keep the close button strictly opt-in (defaults off) so existing dialogs are visually unchanged.
- **Stale gate if streak flow throws before clearing it** → Clear the gate in a `finally`/`whenComplete` around the show path so a thrown exception can't permanently suppress insight sheets.
- **Animation should not start before the sheet settles** → Kick off the controller after the bottom sheet finishes opening (e.g. a short post-open delay / first frame after present), so the user registers the "before" state, then it ticks up.
- **Refactor from `Expanded` to fixed-width cells** changes the current strip layout → Recompute cell width from available width (÷7) capped for large screens; render a few extra cells off-edge inside the `ClipRect` so the incoming day is ready before it scrolls in.
- **Haptic ramp differs across platforms** → iOS `selectionClick` is crisp; Android is coarser, so the ramp feels less granular. Acceptable; no per-intensity control is attempted.
