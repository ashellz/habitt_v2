## 1. Ceiling headroom fix (TimerProvider)

- [x] 1.1 Make the delta guard session/headroom-aware in `lib/providers/timer_provider.dart`: clamp the raw gap to `sanityCeilingSeconds − baselineDurationCompleted − accumulatedSeconds` (floored at 0), preserving the existing `< 0` → 0 clock-backward behavior
- [x] 1.2 Route `sessionElapsedSeconds`, `pause`, `stop`, and `_flush`/`_commit` through the headroom-aware delta, computing the delta from the pre-update `accumulatedSeconds` so a single window cannot overshoot
- [x] 1.3 Confirm `liveProgressSeconds` (baseline + session) and the committed `durationCompleted` both stay ≤ `sanityCeilingSeconds` in the running, paused, and stopped paths

## 2. Pill enter/exit animation

- [x] 2.1 In `lib/widgets/main_page/timer_pill_widget.dart`, stop self-hiding: remove the `hasActiveTimer` `SizedBox.shrink()` early return (visibility gated by the parent) and accept a stable key
- [x] 2.2 In `lib/pages/main_pages/main_page.dart`, wrap the pill mount in an `AnimatedSwitcher` (`SizeTransition` + `FadeTransition`, `easeOutBack` in / `easeIn` out) switching between the keyed `TimerPillWidget` and `SizedBox.shrink()` based on `hasActiveTimer`
- [x] 2.3 Verify the outgoing pill retains its last-rendered content during exit (no empty-frame flash) and the habit list shifts without a layout jump

## 3. Verification

- [x] 3.1 Run `flutter analyze` and confirm no new warnings/errors in the touched files
- [ ] 3.2 Manual smoke (ask the user to test): start a timer with pre-existing baseline duration, leave the app open, confirm the clock caps at exactly 24h (not 24h + baseline); pause/resume repeatedly and confirm no over-cap jump; confirm the pill animates in on start and out on stop with no flash
