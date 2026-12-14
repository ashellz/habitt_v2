## 1. Snapshot additions (Dart)

- [x] 1.1 Confirm what un-checking a done amount/duration habit on the habit card does (reset to 0 or drop below target) and record it in design.md Open Questions
- [x] 1.2 Add `completed` and the `log` object (`type`, `target`, `value` in seconds for durations, `unit`, `step`, `watchLoggable`) to each habit in `WidgetSnapshotBuilder` day blocks, with `v` staying 1
- [x] 1.3 Add top-level `watchAcks` (list of action id strings, max 50) as a builder input
- [x] 1.4 Unit tests: amount, duration, timeOfDay, no tracking type, Health-linked (`watchLoggable` false), optional habit, `watchAcks` passthrough, and the existing snapshot tests still pass
- [x] 1.5 Extend `WidgetSnapshot.swift` with optional `completed`, `log` and `watchAcks`, plus `swift test` cases in `HabittWidgetsCore` (decodes old snapshots without them, decodes new ones); check that the widget extension still builds

## 2. Watch action queue and apply (Dart)

- [x] 2.1 Create `lib/services/watch_action_queue.dart`: `WatchAction` model (`v`, `id`, `type`, `habitId`, `day`, `value`, `at`), JSON decode that tolerates unknown fields, and peek/remove through the native bridge (`habitt/watch#peekActions` / `#removeActions`), which owns the queue
- [x] 2.2 Collapse logic: latest `at` per (habitId, day), dedupe by id, and keep actions whose `v` is unsupported without returning them as applicable
- [x] 2.3 Add `HabitProvider.applyWatchAction` (complete / uncomplete / setAmount / setDuration for the action's day, no sound, Health-linked and timeOfDay guard, drop deleted/paused/missing habits), reusing `completeHabit`, the card's un-check path, `updateHabitAmountCompleted` and `updateHabitDurationCompleted`
- [x] 2.4 Create `lib/services/watch_sync_service.dart`: `drain()` (same navigator/initialized guards as `_drainPendingCompletions`), keep the recent-acks list (persisted, max 50) and feed it to the snapshot builder, and listen on the `habitt/watch` channel for `actionsAvailable`
- [x] 2.5 Wire it in `main.dart`: start after the first frame, drain on start and on resume next to `_drainPendingCompletions`
- [x] 2.6 `WidgetSnapshotService`: after a successful write, call `habitt/watch#pushSnapshot(json)` (iOS only, errors ignored)
- [x] 2.7 Unit tests: collapse/dedupe, unknown `v` kept, apply on today and on yesterday, uncomplete, set amount reaching target completes, Health-linked guard, deleted habit dropped and acked

## 3. iOS phone side (Runner)

- [x] 3.1 Add `ios/Runner/WatchBridge.swift`: activate `WCSession` in `AppDelegate`, and a `habitt/watch` method channel registered when the implicit engine starts (`didInitializeImplicitFlutterEngine`)
- [x] 3.2 `pushSnapshot`: skip when the watch isn't paired or the watch app isn't installed, otherwise `updateApplicationContext(["snapshot": json])`, plus `sendMessage` when `isReachable`
- [x] 3.3 Receive actions from `didReceiveMessage`, `didReceiveMessage(replyHandler:)` and `didReceiveUserInfo`: append to the queue in `UserDefaults.standard` (`habitt_watch_pending_actions`, a JSON array string; dedupe by id) and serve `peekActions` / `removeActions`, then invoke `actionsAvailable` if the channel exists. Reply to `sendMessage` with `{queued: true}`
- [x] 3.4 Check that an action received while the app is suspended is applied and the snapshot is pushed back without opening the app, and that one received while the app is terminated is applied on the next open

## 4. watchOS app target

- [x] 4.1 Add the watchOS app target `HabittWatch` (SwiftUI, watchOS 10, single target, bundle id `com.shellz.habitt.watchkitapp`, embedded in Runner), automatic signing for local builds; check that `flutter build ios` and Runner archive still work
- [x] 4.2 Compile the shared `WidgetSnapshot.swift` into the watch target
- [x] 4.3 `WatchStore` (ObservableObject): `WCSession` delegate, read `receivedApplicationContext` on launch, persist the last understood snapshot locally, handle unsupported `v`
- [x] 4.4 Outbox: create actions (UUID, absolute values, `at`), send with `sendMessage` and fall back to `transferUserInfo`, persist unacked actions, and drop them on `watchAcks` or when the day changes
- [x] 4.5 Pure overlay function (snapshot day block + outbox → rows) in `HabittWidgetsCore`, with `swift test` cases: complete, uncomplete, setAmount reaching target, ack removes overlay, day change drops overlay
- [x] 4.6 Day block selection (today vs `tomorrow` after `nextDayStartsAt`), refreshed when the app becomes active and at `nextDayStartsAt`

## 5. watchOS UI

- [x] 5.1 List screen per the design canvas "Habitt Watch App" (https://claude.ai/artifact/8sT9sXXmQAmTq8FPUPAXTt): "Today" header with done/total bar, groups by part of day plus Optional, rows with emoji, name and progress text (no "Done" text on completed habits; habits without a tracking type show the name only)
- [x] 5.2 Row indicator identical to the phone's `NewHabitProgress`: progress 0 → the app's `check-off-dark` SVG (grey #565963 outline + check), done → `check-on-dark` (accent fill, #0C0C0C check), 0 < progress < 1 → filled pie wedge from 12 o'clock in the accent with a 2px accent ring at 20% opacity. Port the SVG paths and pie geometry exactly
- [x] 5.3 Animate progress, never snap: the row pie tweens to the new value (1250 ms ease-in-out, like the phone), the indicator swaps pie/check with a scale transition (300 ms), and the log view ring animates between values (on crown, +/− and incoming snapshots)
- [x] 5.4 Tap the check to complete/uncomplete with `.success` haptic on completion; tapping the body of an amount/duration row opens the log view; read-only rows show the "updates from your iPhone" note
- [x] 5.5 Log view for amount/duration: +/−, Digital Crown in `step` increments, "value / target unit", ~0.8 s debounce before sending `setAmount` / `setDuration`
- [x] 5.6 Empty states: no snapshot yet, no habits, nothing today, day complete (list still reachable), update needed
- [x] 5.7 Localize the watch UI strings in the same languages as the widget extension's `.lproj` folders
- [x] 5.8 App icon for the watch target

## 6. Docs and wrap-up

- [x] 6.1 Write `docs/watch_app.md`: architecture diagram, snapshot fields, action protocol, queue and acks, Phase A limits, Phase B plan, and the "changing the protocol" versioning checklist
- [x] 6.2 Update `docs/home_widgets.md` for the new snapshot fields and the watch push in `WidgetSnapshotService`
- [x] 6.3 Add a "Watch App" section with a maintenance rule to `CLAUDE.md`
- [x] 6.4 Run `flutter analyze`, `flutter test` and `swift test` in `ios/HabittWidgetsCore`
- [x] 6.5 Ask the user to test on their iPhone and Apple Watch: open watch app, complete/uncomplete, log amount and duration, phone in background vs terminated, phone out of range, theme change
