## 1. Prerequisite

- [x] 1.1 Confirm `duration-seconds-migration` has landed and duration is stored in seconds before starting
      → Archived 2026-07-22; duration/durationCompleted are stored in seconds.

## 2. TimerProvider + persistence

- [x] 2.1 Create `ActiveTimerSession` model: `habitId`, `dayKey`, `accumulatedSeconds`, `lastResumedAt` (UTC), `status` (running/paused)
      → `lib/models/active_timer_session.dart`; also carries `baselineDurationCompleted` (committed progress the session builds on) for no-double-count flushes.
- [x] 2.2 Create `TimerProvider` (ChangeNotifier) holding one nullable session; expose `liveElapsedSeconds`, start/pause/resume/stop, and single-active enforcement
      → `lib/providers/timer_provider.dart`; exposes `sessionElapsedSeconds`, `liveProgressSeconds`/`liveProgressFor(id)`, start/pause/resume/stop/completeToTarget/rebaseline; `start` returns false when another habit is active.
- [x] 2.3 Implement device-local persistence (SharedPreferences JSON or dedicated single-key Hive box), excluded from backup and sync; serialize on every transition
      → SharedPreferences JSON key `activeTimerSession_v1`, persisted on every transition, restored in ctor.
- [x] 2.4 Wire `TimerProvider` into `main.dart` providers
      → `ChangeNotifierProxyProvider<HabitProvider, TimerProvider>`; commits go through new context-free `HabitProvider.commitTimerDuration`.
- [x] 2.5 Implement elapsed computation and D6 clock-guard (backward → add nothing; absurd-forward → cap/ignore)
      → `_guardedDelta`: backward→0, >24h→capped; cold-start flags `_pendingRecoveryPrompt` when a restored running window exceeds the ceiling.

## 3. Start / stop / single-active flow

- [x] 3.1 Route today's duration habit taps to `TimerDialog`; keep past-day duration habits on Log Progress (in `new_habit_progress.dart` and `habit_primary_action_button.dart`)
- [x] 3.2 Implement start; when a session already exists for another habit, prompt to stop the current one first
      → `TimerProvider.start` returns false for a different active habit; `TimerDialog._confirmSwitch` prompts "Stop & start".
- [x] 3.3 Implement stop: bank elapsed seconds into `durationCompleted` for the session `dayKey` via `updateHabitDurationCompleted`, then clear the session
      → `TimerProvider.stop` banks the running window, flushes via `commitTimerDuration(day: session.dayKey)`, then clears.

## 4. TimerDialog logic

- [x] 4.1 Wire the elapsed value (MM:SS), target label, and In progress / Paused status to `TimerProvider`
      → `formatClock` shows `liveProgressSeconds`/target; red/grey dot + status text by state.
- [x] 4.2 Wire the start/pause/resume and stop controls, swapping the play/pause icon by status
      → play↔pause SVG by `isRunning`; stop dimmed/disabled when no active session for this habit.
- [x] 4.3 "Complete habit": fill `durationCompleted` to target, pause, auto-complete, reset timer baseline to target; hide the button once complete while keeping timer controls
      → `TimerProvider.completeToTarget`; button hidden when `progress >= target`; controls remain for overtime.
- [x] 4.4 "Log progress": disable while running with a hint; when paused, allow edit and reset baseline on save so resume continues from the edited value
      → running → snackbar hint; paused → opens LogProgress then `rebaseline(durationCompleted)`.

## 5. Live reflect + overtime ring

- [x] 5.1 Make `NewHabitProgress` (and the primary-action ring) timer-aware: if this habit owns the running session, progress = `(durationCompleted + liveElapsedSeconds) / duration`
      → reads `TimerProvider.liveProgressFor(id)`; pie stays visible through live overtime until committed-complete. Primary-action ring wraps `NewHabitProgress`, so covered.
- [x] 5.2 Boundary-flush `durationCompleted` on pause / stop / complete (no dedicated background flush — resolved; persisted session + D1 recovery + 24h ceiling cover a background kill)
      → flush lives inside `TimerProvider.pause/stop/completeToTarget`.
- [x] 5.3 Add an overlap-aware ring variant (laps + fraction, accent color + tip shadow) to `_CircularProgressPiePainter` and the TimerDialog ring
      → `TimerRingPainter` (dialog) does full lap overlap + tinted overtime arc + tip shadow. The 24px habit pie shows "full" during overtime (lap arcs aren't legible at that size); the dialog ring carries the real overtime visual.
- [x] 5.4 Design + build the TimerDialog progress ring/arc (not yet designed)
      → `TimerRingPainter` stroke ring around the 240px circle. **Visual is a sensible default — worth a design review pass.**

## 6. Timer status widget

- [x] 6.1 Build the main-page timer status widget (elapsed/target, running/paused indicator) under `lib/widgets/main_page/`
      → `TimerStatusWidget` (pill with elapsed/target, status, pause + stop controls).
- [x] 6.2 Show above the habit list while running or paused; hide when stopped; tap opens `TimerDialog`
      → inserted at top of the main-page column; shows globally (not gated by list filters); hidden when no session.

## 7. Guards + recovery

- [x] 7.1 Disable the progress control / primary action for paused or deleted habits with a hint
      → `habit_primary_action_button` shows a snackbar hint and returns for paused/deleted habits.
- [x] 7.2 Clear the active session when its habit is paused, deleted, or archived
      → `HabitProvider.onHabitDeactivated` callback (wired in main.dart to `TimerProvider.clearIfActive`), fired from `removeHabit`/`pauseHabit`.
- [x] 7.3 Cold-start keep/discard prompt for a persisted running session, showing current elapsed (and if it elapsed long ago), applying the clock guard
      → `TimerProvider._restore` flags `_pendingRecoveryPrompt` for a restored running session; `home_page._maybeShowTimerRecovery` shows keep/discard.

## 8. Localization + verification

- [x] 8.1 Add ARB strings (timer states, hints, keep/discard prompt) at the bottom of the ARB files; run `flutter gen-l10n`
      → Added to `app_en.arb` (template); `gen-l10n` run. Other locales fall back to English until translated.
- [x] 8.2 `flutter analyze` and `flutter test` pass
      → `flutter analyze lib/ test/`: no errors. Added `test/providers/timer_provider_test.dart` (8 tests, passing). Only 4 failing tests are pre-existing (insight/notification text, unrelated). `NewHabitProgress` uses `context.select` so non-active rows don't repaint each tick.
- [ ] 8.3 Manual smoke (ask the user to test): start/pause/resume/stop banks time; background 5 min and return; kill and recover; cross-midnight attribution; overtime ring; complete-fills-to-target; log-progress gating

## 9. Design-review refinements (from manual testing)

- [x] 9.1 Fix: paused manual edit didn't re-baseline (timer only matched after stop). Root cause: `rebaseline` was gated on `context.mounted`, which is false after the dialog pops. Now captures the `TimerProvider` before pop and re-baselines unconditionally.
- [x] 9.2 Overtime ring (Apple-style): the progress stroke is a gradient (base color → brighter at the tip). In overtime, a solid completed ring sits underneath and the **entire current lap** is drawn on top as the brighter gradient band, with a soft shadow under the band plus a stronger drop shadow behind the leading tip — so each lap reads as a distinct band lifted onto the ring below, repeating every lap. (Replaces the earlier single-dot tip.)
- [x] 9.3 Smooth motion: progress no longer steps each second — `TimerRingIndicator`/`TimerStadiumIndicator` ease the raw progress linearly over ~1s (`TweenAnimationBuilder`), so the ring glides. The MM:SS clock text still ticks per second.
- [x] 9.4 Pill progress indicator: added `TimerStadiumIndicator` running along the pill border (2px inside), same overtime + tip mechanics as the circle. Shared painters extracted to `lib/widgets/default/timer_progress.dart`.
