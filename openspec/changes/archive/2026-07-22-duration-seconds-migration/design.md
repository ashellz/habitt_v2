## Context

`Habit.duration` and `Habit.durationCompleted` are integer **minutes** today. The same integers are embedded in every `Day` snapshot (via `Habit.copy()`), serialized verbatim by `Habit.toMap()`, written into backup payloads, and merged field-by-field across devices by `Habit.merge()`. None of these layers carries any unit metadata — the "minutes" meaning is purely a convention in the reading code.

Switching the unit to **seconds** is therefore not a localized edit: the same stored bytes silently change meaning. Three data layers reinterpret old values, and each needs an explicit conversion boundary:

1. On-device Hive data (habits box + days box snapshots).
2. Backup payloads (export today, restore possibly months later).
3. Cross-device sync deltas (a peer may be on the old app version mid-rollout).

The codebase already versions backup wrappers (`version: 1/2/3` in `backup_service.dart`) but has **no precedent for a Hive data migration** — this change establishes that pattern.

## Goals / Non-Goals

**Goals:**
- Store and sync duration target/progress in seconds with a single, idempotent local migration.
- Never lose or 60×-distort existing user data, on-device or via backup restore.
- Prevent cross-device corruption while some devices are still on the minutes-era build.
- Add seconds granularity to the Log Progress duration input.

**Non-Goals:**
- The timer feature itself (separate `habit-timer` change; it depends on this landing first).
- Changing amount-tracked habits or any non-duration field.
- Live Activities / notifications.

## Decisions

### D1 — One-time local migration keyed on a persisted `dataVersion`
On startup, before habits are read for display, compare a persisted `dataVersion` (SharedPreferences, default 0) against the seconds-era version (1). If below, walk every `Habit` in the habits box and every habit copy inside every `Day` snapshot, multiply `duration` and `durationCompleted` by 60, persist, then set `dataVersion = 1`.
- **Idempotent:** guarded by the flag, runs exactly once even across crashes (write the flag only after all boxes are rewritten; a re-run before the flag is set re-multiplies — so the flag write must be the final step, and the walk must be all-or-nothing).
- **Alternative considered — infer unit from magnitude** (e.g. "values < N are minutes"): rejected. No safe threshold exists; a real 45-second and a legacy 45-minute are indistinguishable.
- **Alternative considered — add new `durationSeconds` fields, keep minutes fields:** rejected per the exploration; it permanently doubles the field set, complicates merge/backup, and defers the real cutover forever.

### D2 — Migration must be atomic relative to the flag
The migration either completes fully and sets `dataVersion = 1`, or (on interruption) leaves the flag unset and re-runs from scratch. Therefore the migration must **not** partially write multiplied values and then crash before the flag — either rewrite all boxes then flip the flag, or use a scratch/`inProgress` marker so a partial run is detectable and re-doable without double-multiplying. Chosen approach: compute all conversions in memory, write boxes, then set the flag as the last operation; if the app dies mid-write, the un-flipped flag causes a full re-run, so the write pass itself must be re-entrant (convert from the original value, not compound).

### D3 — Backup payload schema version drives restore conversion
Backup payloads embed `durationSchemaVersion`, distinct from the wrapper `version` (which is backup *type*: 1=local, 2=full, 3=delta). Conversion happens in **`BackupData.fromMap`** — the single deserialization chokepoint every ingest path funnels through (crucially including `importLocalData`, the local-file wipe-and-replace that bypasses `_mergeBackupData` — the reason an earlier merge-only version silently failed for local restore):
- Minutes-era payload (no `durationSchemaVersion`, or below the seconds threshold) → multiply duration fields ×60 during deserialization; the returned object reports the seconds-era version.
- Seconds-era payload → deserialize as-is.

Export builders in `backup_service.dart` construct their payload map manually (not via `BackupData.toMap`), so each must explicitly write `durationSchemaVersion: kDurationSecondsDataVersion`; otherwise a fresh seconds export would be misread as legacy and inflated ×60 on restore. `docs/backup_system.md` documents both the read chokepoint and the export tagging rule.

### D4 — Legacy payloads are normalized (upconverted) at the merge boundary
`Habit.merge()` resolves `durationCompleted` as part of the day-state tuple by timestamp, with no unit awareness. During rollout, a minutes-era peer's `30` and a seconds-era peer's `1800` (both "30 min") would merge by timestamp and silently corrupt the loser. `BackupData` carries a `durationSchemaVersion`; **`BackupData.fromMap` upconverts every legacy-minutes payload's `duration`/`durationCompleted` ×60 at deserialization** (see D3), so by the time values reach the merge they are already seconds. This keeps the generic `merge()` primitive unit-agnostic and covers every ingest path (delta merge, full restore, local import, replace) with one chokepoint.

Upconvert-at-boundary is chosen over a hard skip-and-retain-local gate because the day-state completion tuple (`completed`/`skipped`/`amountCompleted`/`durationCompleted`) must resolve as a single unit — skipping only `durationCompleted` would produce contradictory tuples (e.g. `completed = true` with a stale duration). Normalization also preserves legitimate progress made on a not-yet-updated device (its genuine minute value ×60 is the correct second value). The one residual, transient rollout artifact: a habit *completed on a legacy device* echoes `durationCompleted = its target-in-minutes`, which upconverts to an over-target seconds value on the receiver — visually "over 100%" but still `completed`, non-destructive, and it self-heals the next time any updated device writes that field.

### D5 — Seconds input in Log Progress
`DurationProgressInput` gains a seconds wheel alongside hours/minutes. `StateProvider.habitDuration` is already a `Duration`, so the seconds component flows through without an API change; only `LogProgressDialog`'s comparison (`durationCompleted == habitDuration.inMinutes`) changes to `.inSeconds`.

### D6 — Outdated-peer detection and one-time dialog
`BackupData.fromMap` records a receive-side `wasUpconvertedFromLegacy` flag (true when it upconverted a legacy-minutes payload). In `_mergeBackupData`, when the applied payload `isDelta && wasUpconvertedFromLegacy`, the provider sets `_outdatedPeerVersionDetected` — deltas skip the local device by construction, so an applied legacy delta unambiguously means *another* connected device is still on the pre-seconds version (full backups are excluded; they may be the device's own pre-update history). The home page's existing backup listener consumes this and shows a **one-time blocking dialog** (`NewDefaultDialog`, single button) advising the user to update the other device, guarded by an in-memory flag (per session) and a persisted `outdatedPeerVersionWarningShown_v1` pref (once ever).
- **Why a blocking dialog over a dismissible banner:** the mismatch degrades cross-device behavior in ways the user can't otherwise diagnose (the *old* device shows the wrong data, and old code can't self-report), so a single interrupt is warranted; "once ever" keeps it from nagging.
- **Why deltas only:** a full legacy backup can be the user's own history and would false-positive on a single-device user who just updated.

## Risks / Trade-offs

- **[Interrupted migration double-multiplies]** → D2: convert from source value, flip the flag only after a complete write pass; a re-run before the flag re-derives from originals rather than compounding.
- **[Old-backup restore after migration imports minutes-as-seconds]** → D3: payload schema version gates the ×60 upconversion.
- **[Mixed-version multi-device corruption]** → D4: upconvert legacy-minutes payloads to seconds at delta-apply, so a legacy value is never stored at 1/60th. Residual transient artifact (legacy-device completions read as over-target) is non-destructive and self-heals; the window closes once all a user's devices update. Single-device users are unaffected.
- **[Duration-derived stats/insights read stale units]** → audit every reader of `duration`/`durationCompleted` (progress rings, target labels, strength insights, calendar) and confirm seconds interpretation; these are display-only and self-correct once the field is consistent.
- **[Web/desktop builds share the same Hive data]** → migration runs per-install on first launch of the new build; each platform migrates its own local store independently, and sync gating (D4) protects the shared cloud copy.

## Migration Plan

1. Ship the seconds-era build with `dataVersion` migration (D1/D2), backup schema version (D3), and sync gate (D4) together — they are interdependent and must land atomically.
2. First launch: local migration runs once, silently.
3. Rollback: reverting the app build leaves already-migrated local data as seconds interpreted as minutes (60× inflation) — so **rollback is not safe once migration has run**. Treat the release as forward-only; validate thoroughly on internal builds first. If a hotfix is needed, fix forward rather than downgrading.

## Open Questions

- Does the existing sync/delta layer already carry a per-payload version we can gate on (D4), or must one be added? Resolve by reading `docs/backup_system.md` and the delta apply path before implementation.
Answer: Research codebase and find out
- Should the seconds wheel be hidden for habits whose target is a whole number of minutes, to keep the common case simple? (UI polish, decide during build.)
Answer: No, if someone completes only 30 seconds then they would probably like to mark that progress when it's something small like 5 minutes of reading
