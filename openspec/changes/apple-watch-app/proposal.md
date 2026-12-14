## Why

People want to tick off habits without taking out their phone. Habit reminders already show on the Apple Watch and their "Complete" button works there, but that's all the watch can do: there's no way to see today's list, undo a completion or log an amount or a duration. The groundwork the home screen widgets (#27) built makes this much cheaper now. The phone already precomputes a "widget snapshot" of today's habits, and its Swift model is shared and unit tested.

This is ClickUp task 63 (Smartwatch support), started with Apple Watch only. Wear OS follows in a later change.

## What Changes

- **New watchOS app** (SwiftUI, embedded in the iOS app) that shows a single screen: today's habits in app order, grouped like the phone.
  - Tap to complete a habit, or to un-complete one that's done.
  - Log progress for amount habits (+/− and the Digital Crown) and duration habits (minute steps).
  - Habits that can't be logged by hand on the watch (Health-linked, time-of-day) are shown with their state, read-only.
  - Empty states: not set up yet ("Open Habitt on your iPhone"), no habits, nothing today, day complete.
  - No complications, timers or history in this change.
- **Phone → watch sync**: whenever the widget snapshot is written, the phone also sends it to the watch over WatchConnectivity. The watch draws only what the snapshot says and holds no habit, schedule or streak logic.
- **Snapshot additions** (additive, `v` stays 1): per-habit logging info (tracking type, target, current value, unit label, whether it can be logged on the watch) and the ids of watch actions the phone has applied.
- **Watch → phone actions**: the watch sends "set state" actions (complete, uncomplete, set amount, set duration) for a habit and day. The phone stores them in a durable queue and applies them through the existing `HabitProvider` logic.
  - **Phase A (this change):** applied immediately when the Flutter app is running (foreground or suspended in memory), otherwise on the next app open, the same as the notification "Complete" button today. The watch shows the result straight away (optimistically) until the phone confirms.
  - **Phase B (later change, not in scope):** apply actions while the app isn't running, by running Dart in the background when the watch wakes the iPhone app. The design records the approach so Phase A doesn't block it.
- **Protocol versioning** for snapshot and actions, so a watch app and a phone app of different versions behave predictably.
- **Docs**: new `docs/watch_app.md`, `docs/home_widgets.md` updated for the snapshot fields, and a Watch App section plus a maintenance rule in `CLAUDE.md`.

Out of scope: Wear OS, complications/Smart Stack widgets, timers, past days, editing habits, Codemagic/CI setup for the watch target.

## Capabilities

### New Capabilities
- `watch-app`: what the watchOS app shows and lets the user do (list, complete/uncomplete, log progress, read-only rows, empty and out-of-date states).
- `watch-sync`: the phone ↔ watch contract: when the snapshot is sent, the logging fields, the action messages, the durable action queue and when it's applied, optimistic state and acknowledgement, and protocol versioning.

### Modified Capabilities
<!-- None. Notification "Complete" keeps its own queue and behaviour (notification-interactions is unchanged). -->

## Impact

- **iOS project**: new watchOS app target (`HabittWatch`) embedded in Runner, bundle id `com.shellz.habitt.watchkitapp`, new signing/provisioning profile, `project.pbxproj` changes. `WidgetSnapshot.swift` is compiled into the watch target too.
- **iOS native (Runner)**: new `WatchBridge` (a WCSession delegate plus a `habitt/watch` method channel) set up from `AppDelegate`.
- **Dart**: `WidgetSnapshotBuilder` (new additive fields), `WidgetSnapshotService` (also pushes to the watch), new `WatchActionQueue` + `WatchSyncService` (drain/apply, wired next to `_drainPendingCompletions` in `main.dart`), `HabitProvider` (an "apply watch action" entry point that reuses `completeHabit`, `updateHabitAmountCompleted` and `updateHabitDurationCompleted`).
- **Tests**: Dart unit tests for the builder fields, queue collapsing and action application. Swift tests in `HabittWidgetsCore` for decoding the new fields and for overlaying actions on the snapshot.
- **Stores**: the App Store listing needs Apple Watch screenshots when this ships. No server, no new data leaves the user's devices.
- **No Hive or data model migration.**
