## Why

The duration-habit timer's 24h sanity ceiling is applied only to the running-window delta, not to the total the user sees. Any `durationCompleted` logged before the timer started (the baseline) — and any time already banked across pause/resume cycles — is added *on top* of the cap, so a timer left open displays a clock that creeps past 24h before freezing. Separately, the main-page timer pill pops in and out with no transition, which feels abrupt.

## What Changes

- Fix the sanity ceiling so the live timer clock (and the banked `durationCompleted`) never exceeds 24h: the delta is clamped against the **remaining headroom** (`ceiling − baselineDurationCompleted − accumulatedSeconds`) instead of the raw 24h window. This also closes a latent leak where repeated pause/resume cycles could each re-add a full 24h delta on top of already-accumulated time.
  - **BEHAVIOR CHANGE:** a habit that already has a large baseline for the day gets proportionally less timer headroom (e.g. 23h of prior duration → the timer caps after ~1h). Accepted as coherent with a per-day 24h ceiling.
- Animate the main-page timer pill in when a timer starts and out when it stops, using an `AnimatedSwitcher` (size + fade) lifted to the mount point so the outgoing pill retains its captured habit data during the exit transition.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `habit-timer`: the sanity-ceiling requirement changes from capping the per-window delta to capping total live progress (baseline + accumulated + delta) at the ceiling.
- `timer-status-widget`: the widget's appearance/disappearance gains an animated enter/exit transition requirement.

## Impact

- `lib/providers/timer_provider.dart` — `_guardedDelta` becomes headroom-aware (needs the active session's baseline + accumulated); affects `sessionElapsedSeconds`, `stop`, `pause`, and `_flush`/`_commit`.
- `lib/pages/main_pages/main_page.dart` — wrap the pill mount in `AnimatedSwitcher`; lift the `hasActiveTimer` decision here.
- `lib/widgets/main_page/timer_pill_widget.dart` — no longer self-hides (parent gates visibility); accepts a `ValueKey`.
- Docs: none required (timer system is spec-tracked, not in a `docs/` guide).
- No Hive model, migration, or persistence-format changes.
