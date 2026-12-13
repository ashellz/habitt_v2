## Context

- All habit data lives in Hive and only the main Flutter isolate touches it. Completing a habit is more than a field write: `HabitProvider.completeHabit` and friends update period counters, streaks and stats, reschedule notifications, respect Health manual overrides and notify the widget snapshot.
- The home screen widgets (`docs/home_widgets.md`) solved the read side for code outside Flutter. `WidgetSnapshotBuilder` produces a JSON snapshot (`v` 1) with today/tomorrow blocks, localized names, theme accents and progress text. `WidgetSnapshotService` writes it (debounced, only when changed, flushed on pause). `ios/HabittWidgetsCore/Sources/.../WidgetSnapshot.swift` decodes it and is unit tested with `swift test`.
- Notification "Complete" already works from the watch (the user confirmed this on their own Apple Watch). It runs a `SilentBackgroundAction` that enqueues into `PendingCompletionQueue` (shared_preferences), and `main.dart` drains the queue on start/resume through `HabitProvider.applyDeferredCompletion`. So the "apply on next open" behaviour is already familiar to users.
- The iOS app uses the UIScene lifecycle with an implicit Flutter engine created by `FlutterSceneDelegate` (see `AppDelegate.swift`). This matters for background work (see Phase B).
- The user owns an Apple Watch, and iOS goes first. Codemagic is ignored for now: builds and installs are local, through Xcode.

## Goals / Non-Goals

**Goals:**
- A small, fast watchOS app: today's list with complete/uncomplete and amount/duration logging.
- The phone stays the single source of truth, and no habit logic is duplicated in Swift.
- Watch actions are never lost, are idempotent and are applied through the same Dart code the app uses.
- Feels instant on the watch (optimistic), and is correct once the phone has applied the action.
- A protocol that can change without breaking a watch app and a phone app on different versions.
- A clear path to Phase B (apply while the app isn't running) without rework.

**Non-Goals:**
- Wear OS, complications/Smart Stack, timers, past days, habit editing, standalone watch use without the phone ever being reachable.
- Replacing Hive.
- Codemagic/TestFlight automation for the watch target.

## Decisions

### D1. Keep Hive. Don't switch to a database native code can read

Asked: "Is there a database that's not Hive that can talk directly to native platforms?" Yes, there are several:

| Option | Native access | What it would really give us |
|---|---|---|
| SQLite (drift / sqflite) | Swift (GRDB/SQLite3) and Kotlin (Room/SQLite) can open the same file | Native can read/write rows |
| ObjectBox | Official Dart + Swift + Kotlin bindings, same store | Same, with typed objects |
| Realm | Dart + Swift + Kotlin SDKs | Same. The Dart SDK is less active |

None of them removes the actual problem. A watch tap isn't "write one row". It's the whole of `completeHabit` (streak, period counters, stats caches, notification rescheduling, Health manual override, timers, snapshot refresh). With a shared database we'd either rewrite that logic in Swift and later Kotlin (three implementations that drift apart), or write raw rows and leave streak and stats wrong until Dart fixes them, which is the same delay as the queue but riskier. On top of that, the watch is a separate device, so it can't share the phone's file anyway: everything still goes over WatchConnectivity. Moving all user data and backups (the encrypted backup format, restore and merge) to a new store is a large, risky migration with no user-visible benefit.

**So:** keep Hive. The "real deal" is getting *Dart* to run when the watch sends an action (Phase B), not getting Swift to write the database. This is also how comparable cross-platform apps do it: native receives, shared logic applies.

### D2. The phone pushes the snapshot it already builds, with additive logging fields

`WidgetSnapshotService`, after a successful write, also calls `habitt/watch#pushSnapshot(json)`. Natively, `WatchBridge` calls `WCSession.updateApplicationContext(["snapshot": json])`. That's latest-wins, delivered when the watch app next runs, and fine for a single document. When `isReachable`, it also sends a `sendMessage` so an open watch app updates within about a second.

New per-habit fields in `DayBlock.habits[]` (additive, `v` stays 1, widgets ignore them):

```jsonc
"log": {
  "type": "amount" | "duration" | "timeOfDay" | null,  // HabitTrackingType
  "target": 10,            // amount, or duration in seconds
  "value": 8,              // amountCompleted / durationCompleted (seconds)
  "unit": "pages",         // amountLabel, already localized/pluralized like the card
  "step": 1,               // amount: 1. duration: 60 (seconds)
  "watchLoggable": true    // false: Health-linked, timeOfDay, or no manual logging
},
"completed": true          // the habit's own completed flag (state "done" may also come from target reached)
```

Also `"healthLinked": bool` inside `log` (complete/uncomplete is blocked for Health-linked and time-of-day habits too, not only logging).

Top level: `"watchAcks": ["<actionId>", ...]` holds the ids of the last 50 watch actions the phone applied (see D5).

Alternatives considered: a separate watch-only snapshot (two builders to keep in sync, not worth it), or the watch reading the App Group (the watch is a different device, so it can't).

### D3. The watch app reuses the widget model source

The `HabittWatch` target compiles the same `WidgetSnapshot.swift` file the widget extension does (the file is already shared with the `HabittWidgetsCore` package for tests). The new fields go there, with tests. The watch logic is: pick the day block (today, or tomorrow once `nextDayStartsAt` has passed), overlay pending actions (D5), render. Accent colours come from `theme.dark` (the watch is always dark). UI strings use the watch target's own `.lproj` files, the same set as the widgets. Habit names come from the snapshot already localized.

Minimum deployment: watchOS 10 (SwiftUI `NavigationStack`, `.digitalCrownRotation` improvements; covers Series 4 and later). Single-target watch app embedded in Runner, bundle id `com.shellz.habitt.watchkitapp`.

### D4. Actions are absolute "set state" messages, not deltas

```jsonc
{
  "v": 1,
  "id": "6F1C…",               // UUID, generated on the watch
  "type": "complete" | "uncomplete" | "setAmount" | "setDuration",
  "habitId": 5,
  "day": "2026-11-25",         // the dayKey of the block the user acted on
  "value": 8,                  // setAmount: count. setDuration: seconds. absent otherwise
  "at": "2026-11-25T08:31:02"  // watch local time, for ordering
}
```

Absolute values make retries and duplicates harmless. "+1" sent twice would be wrong, "set 8" sent twice isn't. Crown scrubbing is debounced on the watch (send about 0.8 s after the value settles), so only the final value is sent.

Transport from the watch: `sendMessage` when the iPhone is reachable (this wakes the iPhone app in the background), with `transferUserInfo` as the guaranteed fallback when it isn't, or when `sendMessage` fails. Both paths end up in the same native handler.

### D5. Durable queue on the phone, collapsed per habit and day, with acks back to the watch

`WatchBridge` (native) writes every received action into a durable queue before doing anything else: a JSON array string in `UserDefaults.standard` under `habitt_watch_pending_actions`. The bridge owns the queue and Dart only reaches it through `habitt/watch#peekActions` / `#removeActions(ids)`, so a removal on the Dart side can never race an append from a WatchConnectivity callback (both run on the main thread, in order). Writing a shared_preferences key from both sides would lose actions in that window. Collapse rule: per `(habitId, day)` keep only the action with the latest `at`. Duplicate ids are dropped.

Then:
- **Flutter engine running** (foreground, or suspended but still in memory and woken by `sendMessage`): native invokes `habitt/watch#actionsAvailable`. Dart's `WatchSyncService.drain()` applies them.
- **Not running**: the action stays queued. `main.dart` drains it on start/resume, next to `_drainPendingCompletions` (same "navigator ready / habits initialized" guards).

Applying (Dart, `HabitProvider.applyWatchAction`), for the habit on that day (today's list or `getHabitsFromDay(hydrateMissing: true)`, as `applyDeferredCompletion` does):
- `complete`: if not completed, run `completeHabit(..., playSound: false, day:)`.
- `uncomplete`: if completed, run the same un-check path the habit card uses for that day.
- `setAmount` / `setDuration`: `updateHabitAmountCompleted` / `updateHabitDurationCompleted` with the value. Ignored when `watchLoggable` would be false (Health-linked, etc.) as a guard against an old watch.
- Unknown habit, or a deleted/paused habit: drop it, and still ack it.

After applying, the ids are removed from the queue and added to `watchAcks`. The snapshot write that follows (`HabitProvider` notifies) carries them to the watch.

The watch keeps an outbox of sent-but-unacked actions and draws `snapshot + outbox overlay`. An action leaves the outbox when its id shows up in `watchAcks`, or when its `day` is no longer the shown day. So the watch shows the user's change straight away, and the phone's real numbers (e.g. the streak) appear once it's applied.

Conflict policy: the phone is the authority, actions are applied in `at` order, and the snapshot that follows is the truth. If the user changes the same habit on the phone while a watch action is still queued, the watch action is applied after it when the queue drains. That's acceptable in Phase A and noted as a risk.

### D6. Versioning ("let me know how")

Two version numbers, both majors, bumped **only** for breaking changes. Adding a field never bumps them.

- **Snapshot `v`** (already exists, shared with widgets). The watch knows the highest `v` it supports. If it gets `v` > supported, it shows "Update Habitt on your iPhone/Watch" and keeps the last snapshot it understood. Unknown fields are always ignored (Swift `Decodable` with optionals, which is already the widget pattern).
- **Action `v`**. The phone must accept every action version it has ever shipped (old watch, new phone is the common case). If it gets an action `v` it doesn't know (new watch, old phone), it keeps it in the queue unapplied, so it's applied after the phone app updates, rather than dropped.
- The watch app sits inside the iOS app and normally updates with it, so version skew is short-lived. The rules above make that window safe.
- `docs/watch_app.md` gets a small "changing the protocol" checklist: additive by default, bump + handle both directions when breaking, update the Swift and Dart tests.

### D7. Phase B (later change): apply while the app isn't running

Recorded so Phase A stays compatible. Nothing here is built now.

`sendMessage` from the watch launches the iPhone app in the background. Under the UIScene lifecycle no scene connects on a background launch, so the implicit engine may not start. Phase B adds a small headless `FlutterEngine` in `WatchBridge` with its own Dart entrypoint (`@pragma('vm:entry-point') watchApplyMain`). It opens Hive, loads just enough provider state to run the same apply code, drains the queue, writes the snapshot, pushes it to the watch and exits. Its open questions: whether `HabitProvider` can run without a `BuildContext` (today `completeHabit` takes one), Hive's single-writer rule if the UI engine starts meanwhile (a lock file or only-when-no-scene guard), and the ~30 s background budget. Phase A's queue, ids, acks and apply function are exactly what Phase B calls, so nothing gets thrown away.

## Risks / Trade-offs

- [The app isn't running when the user acts on the watch, so the streak, widgets and phone don't update until it opens] → The optimistic watch UI hides this on the watch. Phone-side it's the existing notification behaviour. Phase B removes it.
- [Phone-side edit and queued watch action for the same habit/day] → The watch action wins when drained (`at` order). Rare, and visible immediately in the app. Revisit in Phase B.
- [`updateApplicationContext` is throttled/coalesced by the system] → It's latest-wins, which is what we want. `sendMessage` covers the "watch app open" case.
- [`completeHabit` needs a `BuildContext`] → Phase A drains on the main isolate with the navigator context, as `_drainPendingCompletions` does. Phase B needs a context-free path (noted in D7).
- [The Xcode project gets a new target, signing and an embedded app, so local builds break if profiles are missing] → Automatic signing for local builds, and the Codemagic setup is deferred and explicitly out of scope.
- [The snapshot grows] → It's a few hundred bytes per habit, well inside the application context limits.
- [Crown logging sends a burst] → Debounce plus absolute values plus collapse per habit/day.

## Migration Plan

No data migration. Ships as part of a normal iOS release: the watch app installs on paired watches with the iOS app (or from the Watch app's "Available apps"). Rollback means removing the embedded target. Queued actions stay harmless in shared_preferences and can be cleared on the next launch.

## Open Questions

- ~~Should `uncomplete` of an amount/duration habit reset the value to 0?~~ Resolved: yes. Un-checking on the card runs `Habit.completeHabit()`, which sets `amountCompleted`/`durationCompleted` to 0, and the watch overlay mirrors that.
- Should optional habits be shown on the watch? Default: yes, in their own "Optional" group at the bottom, the same as the phone.
- Haptics on completion (`.success`)? Default: yes, a single tap. No sound.
