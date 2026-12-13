## Context

Duration habits store target/progress in seconds (delivered by the `duration-seconds-migration` change, a hard prerequisite). Tapping a duration habit currently opens `TimerDialog`, which is visually designed but has no logic — the timer value, controls, and buttons are all placeholders. Completion state lives per-day in `Day` snapshots and is written through `HabitProvider.updateHabitDurationCompleted` → `updateHabitInDB`, which does a Hive `save()`, rebuilds and `put`s a whole `Day`, and schedules a sync — far too heavy to run every second.

The app already has app-lifecycle observers in both `main.dart` and `home_page.dart`, and stores all timestamps in UTC.

## Goals / Non-Goals

**Goals:**
- Accurate elapsed time across foreground, background, and full app kill.
- Live progress reflection without per-second persistence.
- One active timer, cleanly modeled.
- Time attributed to the day the session started.
- Overtime beyond target, rendered as an overlapping ring.

**Non-Goals:**
- iOS Live Activities / Dynamic Island; Android foreground-service notifications (deferred).
- Multiple concurrent timers.
- Changing how amount habits work.
- Any duration storage/unit concerns (owned by `duration-seconds-migration`).

## Decisions

### D1 — Wall-clock is the source of truth, the Dart timer only ticks the UI
The active session stores `accumulatedSeconds` (banked before the last resume) and `lastResumedAt` (a UTC wall-clock timestamp), plus `status` (running/paused). Elapsed = `accumulatedSeconds + (running ? now - lastResumedAt : 0)`. A `Timer.periodic(1s)` only drives repaints; it is never the count. This makes background/kill/resume math a subtraction and needs no background execution.
- **Alternative — run an actual countdown Timer:** rejected; it stops in the background and drifts.

### D2 — Single active timer as a nullable session object
`TimerProvider` holds one nullable `ActiveTimerSession { habitId, dayKey, accumulatedSeconds, lastResumedAt, status }`. Starting a timer while one exists prompts to stop the current one first. This keeps the status widget and persistence trivially unambiguous.

### D3 — Device-local persistence, excluded from backup and sync
The session is serialized to a small dedicated store (SharedPreferences JSON or a dedicated single-key Hive box) on every state transition and on background. It is **not** part of the habits/days boxes, **not** in backup payloads, and **not** synced — it is single-owner, ephemeral, device-local. This avoids polluting cross-device merge (a live `lastResumedAt` would otherwise churn day-state timestamps).

### D4 — Live reflect, boundary persist
The progress circle reflects the running timer live by having `NewHabitProgress` (and the primary action ring) ask `TimerProvider`: if this habit has the active running session, progress = `(durationCompleted + liveElapsedSeconds) / duration`; otherwise `durationCompleted / duration` as today. `durationCompleted` is flushed to the DB only at **boundaries**: pause, stop, and complete (no dedicated background flush — see Resolved Decisions; the persisted session + D1 wall-clock recovery cover a background kill). On stop, `durationCompleted += bankedSeconds` via the existing `updateHabitDurationCompleted` path (which also handles auto-complete and day snapshot writes).
- **Alternative — write durationCompleted every second:** rejected; flash wear, battery, a scheduled sync per tick.

### D5 — dayKey captured at start
The session records `dayKey` at start. All banked time flows into that day's habit, even if the wall clock crosses midnight mid-session (matches how the user reasons about a late-night session belonging to "today"). Flush always targets that `dayKey` via `updateHabitDurationCompleted`'s day-targeting.

### D6 — Resume/clock-tamper guard
On resume (foreground or cold start): `delta = now - lastResumedAt`.
- `delta < 0` (clock moved back) → add nothing, reset `lastResumedAt = now`.
- `delta > sanityCeiling` (**24 hours**) → cap or ignore, and surface via the cold-start keep/discard prompt.
- otherwise → `accumulatedSeconds += delta`.
All timestamps UTC to dodge timezone/DST shifts. **Resolved:** `sanityCeiling = 24h` — a single focus session is never legitimately longer, and 24h is an intuitive "you left it running overnight" threshold.

### D7 — Complete / Log-progress interactions
- **Complete habit** (shown only while below target): set `durationCompleted = duration` (fill), pause the timer, habit auto-completes; reset the timer baseline to `duration` so any resumed overtime banks from there. Once complete, hide the Complete button but keep timer controls for overtime.
- **Log progress** (manual): disabled while running (hint: pause to edit). When paused, editing is allowed; on manual save, reset the timer baseline so resume continues from the edited `durationCompleted` rather than the pre-edit value.

### D8 — Overtime ring
With `durationCompleted` allowed to exceed `duration`: `laps = durationCompleted ~/ duration`, `fraction = (durationCompleted % duration) / duration`. When `laps >= 1`, draw the full base ring then overlay the fractional arc in an accent color with a shadow at the leading tip. The existing `_CircularProgressPiePainter` and the (still-to-design) TimerDialog ring both get this overlap-aware variant.

### D9 — Guards
- Habit primary action / progress control disabled when `isPaused == true` or `isDeleted == true`, with a hint on tap.
- `TimerDialog` opens only for today's habit; when `selectedDate` is a past day, duration habits go straight to Log Progress (as today).
- Deleting / pausing / archiving a habit that owns the active session clears the session.

### D10 — Cold-start recovery
On launch, if a persisted running session exists, apply D6's guard and present a keep/discard prompt showing current elapsed (and noting if it elapsed long ago). Keep → resume; discard → clear session without banking.

## Risks / Trade-offs

- **[Background is untrusted for execution]** → D1 needs no background work; time is recomputed on resume from the timestamp.
- **[Completed lag vs. visible timer]** → live-reflect (D4) keeps the circle accurate even though `durationCompleted` lags until a boundary flush; on stop the flush reconciles.
- **[Manual edit races the running timer]** → D7 disables manual edit while running and resets baseline on paused-edit.
- **[Session references a stale/removed habit]** → D9 clears the session on delete/pause/archive; cold-start recovery re-validates the habit exists.
- **[Clock manipulation inflates time]** → D6 caps backward and absurd-forward deltas.
- **[Overtime unbounded growth]** → acceptable; overtime is a feature, `durationCompleted` simply grows; ring wraps via modulo.

## Migration Plan

- No data migration (seconds already delivered by `duration-seconds-migration`). Purely additive: new provider + store + dialog logic + status widget.
- Rollback-safe: removing the feature leaves `durationCompleted` values valid; only the ephemeral timer store is orphaned (ignorable).

## Resolved Decisions (from open questions)

- **`sanityCeiling` (D6): 24 hours.** A single focus session is never legitimately longer; 24h reads as the intuitive "left it running overnight" threshold.
- **Status widget visibility (D2 / timer-status-widget): always show while a timer is active, globally.** It appears on the main page whenever a timer has started, even if the active habit is filtered out of the current view (category/time filter). The widget is not gated by the visible habit list.
- **Background flush: not needed.** No dedicated flush-on-background. `durationCompleted` is persisted on pause/stop/complete, and D1's wall-clock recovery plus the D6 24h ceiling cover an app kill from the background, so a separate background flush would be redundant.
