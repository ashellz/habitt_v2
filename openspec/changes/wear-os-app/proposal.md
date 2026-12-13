## Why

The Apple Watch app (PR #36, `openspec/changes/apple-watch-app`) lets iPhone users see today's habits and tick them off from the wrist. Android users with a Pixel Watch or Galaxy Watch have nothing beyond mirrored notifications. ClickUp task 63 (Smartwatch support) asked for both platforms, iOS first. The protocol, the snapshot fields and the Dart side (`WatchSyncService`, `applyWatchAction`, acks, versioning) were built to be platform-neutral, so Wear OS now only needs a native watch app and an Android transport.

## What Changes

- **New Wear OS app** (Kotlin, Compose for Wear OS Material 3, Wear OS 3+), a new Gradle module `android/wear` with the same package name as the phone app (`com.shellz.habitt`, required by the Data Layer). Same scope as the watchOS app:
  - Today's habits in app order, grouped like the phone (Any time, Morning, Afternoon, Evening, Optional), with a done/total bar.
  - Tap the check to complete or un-complete. A plain habit's whole row is the check.
  - Log amount habits (rotary input and −/+, step 1) and duration habits (step 1 minute) on their own screen, sending one absolute value after it settles.
  - Health-linked (Health Connect) and time-of-day habits are read-only, with a note.
  - States: not synced yet ("Open Habitt on your phone"), no habits, nothing today, day complete (list still reachable), update needed.
  - Same visuals as the watchOS app: the phone's check/pie indicator, green done rows, the app's streak flame and Health Connect art, the snapshot's dark accent, round-screen layout.
  - No tiles, complications, timers or past days.
- **Phone → watch**: whenever the widget snapshot is written, the phone also puts it in a Data Layer `DataItem` (`/habitt/snapshot`, urgent). The `habitt/watch` method channel gets an Android implementation (`WearBridge`).
- **Watch → phone**: the same action JSON as the Apple Watch. Sent as a `MessageClient` request to the phone (the phone replies once the action is in its durable queue); if there's no reply, the watch writes it as a `DataItem` (`/habitt/action/<id>`), which the Data Layer delivers once the devices reconnect.
- **Phone queue**: a `WearableListenerService` appends every received action to a native durable queue first, then tells Dart (`actionsAvailable`) if the Flutter engine is running. Dart reads and removes only through `peekActions` / `removeActions`, exactly like `WatchBridge` on iOS. `WatchSyncService`, `collapseWatchActions`, `applyWatchAction` and the acks are reused unchanged; `WatchChannel.isAvailable` now also covers Android.
- **Snapshot**: additive Wear OS strings (`wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody`) so the watch says "phone" and "Health Connect" instead of "iPhone" and "Apple Health". `v` stays 1. No other snapshot change. A fourth new string, `wearOpenOnPhone`, is only in the watch's own resources (it shows before any snapshot arrived).
- **Shared Kotlin model**: `WidgetSnapshot.kt` moves to a small pure-Kotlin module shared by the home screen widgets and the watch app, extended with the watch fields (`completed`, `log`, `watchAcks`, `strings` labels, `peekVersion`), plus a Kotlin port of `WatchOverlay` / `WatchAction`, JVM unit tested.
- **Docs**: `docs/watch_app.md` covers Wear OS (transport, queue, building, emulator pairing), `docs/home_widgets.md` notes the moved model, `CLAUDE.md`'s Watch section mentions Wear OS.

Out of scope: tiles and complications, timers, past days, editing habits, Phase B (applying while the phone app isn't running), standalone use without a phone, a phone-side "install on watch" prompt, Codemagic / Play Console setup for the Wear OS release.

## Capabilities

### New Capabilities
- `wear-app`: what the Wear OS app shows and lets the user do (list, complete/uncomplete, log progress with rotary input, read-only rows, empty and out-of-date states, look and language).
- `wear-sync`: the Android phone ↔ Wear OS contract: snapshot as a Data Layer item, actions as requests with a durable fallback, the native queue and when it's applied, optimistic state and acks, version handling, shared with the Apple Watch protocol.

### Modified Capabilities
<!-- None in openspec/specs. The Apple Watch capabilities (watch-app, watch-sync) are still in the unarchived apple-watch-app change; this change reuses their protocol without changing it. -->

## Impact

- **Android build**: new modules `:wear` (Wear OS app) and `:habitt-core` (shared snapshot model), `settings.gradle.kts` includes them. New dependencies: `com.google.android.gms:play-services-wearable` (phone and watch), Compose for Wear OS Material 3, `androidx.wear:wear`, `kotlinx-coroutines-play-services`. The watch app is a separate APK/AAB with the same package and signing key as the phone app, and its own version code range.
- **Android native (phone)**: new `WearBridge` (channel, queue, DataClient), `WearActionListenerService` (manifest), `res/values/wear.xml` capability. `MainActivity` registers the channel. Widgets import the model from the shared module.
- **Dart**: `WatchChannel.isAvailable` includes Android; `WidgetSnapshotBuilder` adds three strings; comments and names that say "Apple Watch" become platform-neutral where they're shared. No change to `WatchSyncService` logic.
- **Localization**: four new ARB keys (`wearOpenOnPhone`, `wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody`) at the bottom of every ARB file; the watch's own Android string resources are generated from the ARB files.
- **Tests**: Kotlin JVM tests for the model, overlay and queue; existing Dart tests extended for the new strings and Android channel availability.
- **Stores**: Play Console needs the Wear OS form factor opted in, with watch screenshots, when this ships. No Habitt server. The Data Layer runs through Google Play services on both devices: over Bluetooth or local Wi-Fi when they're close, and it can relay through Google's cloud when the watch is on Wi-Fi/LTE away from the phone (see design D9).
- **No Hive or data model migration.**
