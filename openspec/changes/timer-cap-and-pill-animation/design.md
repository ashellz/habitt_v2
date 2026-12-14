## Context

The duration timer is implemented in `TimerProvider` (`lib/providers/timer_provider.dart`) over an `ActiveTimerSession` model. Live progress is:

```
liveProgressSeconds  = baselineDurationCompleted + sessionElapsedSeconds
sessionElapsedSeconds = accumulatedSeconds + _guardedDelta(lastResumedAt)
```

`_guardedDelta` clamps `now − lastResumedAt` to the `sanityCeilingSeconds` (24h) window and is used both for the live display and when banking time on `pause`/`stop`/`_flush`. The 24h ceiling (design D6 of the `habit-timer` change) exists to reject *implausible deltas* from a killed app resuming with a stale `lastResumedAt`, or from clock tampering.

Because the ceiling is applied to the per-window delta only, `baselineDurationCompleted` and `accumulatedSeconds` are added *after* the cap. A fresh timer left open therefore freezes its displayed clock at `baseline + 24h`, and pause/resume cycles can each re-add up to a full 24h on top of already-banked time.

The main-page timer pill (`TimerPillWidget`, mounted in `main_page.dart`) self-hides via `SizedBox.shrink()` when `hasActiveTimer` is false, so it appears and disappears with no transition.

## Goals / Non-Goals

**Goals:**
- The live timer clock and the banked `durationCompleted` never exceed the 24h sanity ceiling, accounting for pre-existing baseline and already-accumulated time.
- The main-page pill animates in on timer start and out on timer stop, without a layout jump and without an empty-frame flash on exit.
- Keep the fix internal to `TimerProvider` and the pill mount — no model, persistence, or migration changes.

**Non-Goals:**
- The cold-start "keep or discard" recovery prompt (`_pendingRecoveryPrompt` currently has no consumer) — tracked separately, out of scope here.
- Asymmetric bespoke enter/exit transitions requiring a custom `AnimationController` — the `AnimatedSwitcher` feel is sufficient.
- Stopping the 1s ticker once the cap is reached (optional micro-optimization, not required).

## Decisions

### D1 — Ceiling caps total live progress, via remaining headroom
The delta is clamped against remaining headroom rather than the raw 24h window:

```
headroom = sanityCeilingSeconds − baselineDurationCompleted − accumulatedSeconds   (clamp ≥ 0)
delta    = raw < 0 ? 0 : min(raw, headroom)
```

This guarantees `baseline + accumulated + delta ≤ 24h` for both the live display and the value banked by `_flush`/`_commit` (which reuse the same delta), keeping display and stored progress consistent. `_guardedDelta` becomes session-aware — it takes the active session (or its baseline+accumulated) instead of only `lastResumedAt`.

**Alternatives considered:**
- *Cap the session runtime only* (`accumulated + delta ≤ 24h`, ignore baseline): still lets the display read `baseline + 24h`, so it does not fix the reported symptom. Rejected.
- *Cap `liveProgressSeconds` at the read site only*: fixes the display but not the banked value (`_flush`/`_commit` still write an over-cap number), causing display/storage divergence. Rejected in favor of capping the shared delta.

### D2 — Pill animation via `AnimatedSwitcher` lifted to the mount point
Wrap the pill mount in `main_page.dart` in an `AnimatedSwitcher` (`SizeTransition` + `FadeTransition`, matching the switcher already directly below it), and move the `hasActiveTimer` gate up to the switcher child:

```dart
AnimatedSwitcher(
  duration: const Duration(milliseconds: 300),
  switchInCurve: Curves.easeOutBack,
  switchOutCurve: Curves.easeIn,
  transitionBuilder: (child, anim) => SizeTransition(
    sizeFactor: anim, axisAlignment: -1,
    child: FadeTransition(opacity: anim, child: child),
  ),
  child: timer.hasActiveTimer
      ? const TimerPillWidget(key: ValueKey('timer-pill'))
      : const SizedBox.shrink(),
)
```

`AnimatedSwitcher` retains the *outgoing* pill element (frozen at its last-rendered frame, habit data still captured) during the exit transition, which sidesteps the core problem: on stop, `activeHabitId` becomes null immediately, so a self-rendering pill could not build its content to animate out. `TimerPillWidget` stops self-hiding (parent gates visibility) and takes a stable `ValueKey`.

**Alternatives considered:**
- *Self-rendered `AnimatedSize`/`AnimatedOpacity` inside the pill*: hits the null-habit-on-exit problem and needs guard plumbing. Rejected.
- *Custom `AnimationController` wrapper*: more control (true asymmetric in/out), but re-introduces the exit-data problem and is heavier than warranted. Deferred to a future enhancement if needed.

## Risks / Trade-offs

- **[High baseline starves timer headroom]** → With a large same-day baseline, a new timer caps early (23h baseline → ~1h of timer). Accepted: coherent with a per-day 24h ceiling, and 23h of prior daily duration is itself implausible.
- **[Headroom math on a paused session]** → `pause`/`stop` bank `accumulated += delta`; the headroom must be computed *before* mutating `accumulated` so a single window can't overshoot. Mitigation: compute delta from the pre-update `accumulated`, which the current call order already does.
- **[`AnimatedSwitcher` size animation includes the pill's own padding]** → The pill's `Padding` is inside `TimerPillWidget`, so `SizeTransition` collapses the full block cleanly; verify no double-padding with the surrounding `habitBg` container during manual smoke.
- **[Outgoing pill shows a stale frame during exit]** → Intended: the frozen last-good frame fading out reads correctly; no live data needed during the ~300ms exit.
