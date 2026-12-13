## Context

- The Apple Watch app (PR #36, `openspec/changes/apple-watch-app`, `docs/watch_app.md`) established the contract: the phone is the single source of truth, the watch draws the widget snapshot (`v` 1, with `completed`, `log`, `strings` labels and `watchAcks`) and sends absolute actions (`complete`, `uncomplete`, `setAmount`, `setDuration`) that the phone queues natively and applies through `HabitProvider.applyWatchAction`. That contract is unchanged here.
- The Dart side is already platform-neutral except `WatchChannel.isAvailable` (iOS only). `WatchSyncService` drains through the `habitt/watch` method channel (`peekActions`, `removeActions`, `pushSnapshot`, `drainDone`, and `actionsAvailable` from native).
- Android home screen widgets (Jetpack Glance) already parse the snapshot in Kotlin (`android/app/.../widgets/WidgetSnapshot.kt`, JVM tested in `app/src/test`), but without the watch fields.
- `android/` today has one module, `:app` (Flutter, Kotlin 2.3, AGP 8.11, compileSdk 36, minSdk 26, Compose compiler plugin already applied for Glance). Signing comes from the gitignored `android/key.properties` (debug and release keys).
- The ARB files cover en, bs, de, es, fr, it, pt, tr. `tool/gen_android_widget_strings.dart` already generates Android string resources from them.
- Nobody on the team is known to own a Wear OS watch, so the Wear OS emulator paired with a phone emulator is the main test bed. No Wear OS system image is installed on this Mac yet (phone images: android-30, android-36 Play Store, AVD `Pixel_9`).

## Goals / Non-Goals

**Goals:**
- Feature parity with the watchOS app on Pixel Watch / Galaxy Watch (Wear OS 3+), with the same look adapted to a round screen.
- Reuse the protocol, the Dart sync code and the phone-side apply logic unchanged. One protocol for both watches.
- Actions are never lost: durable on the phone before anything else, durable fallback on the watch when the phone doesn't confirm.
- The watch logic is unit tested on the JVM, like `HabittWidgetsCore` on iOS.

**Non-Goals:**
- Tiles, complications, ongoing activities, timers, past days, habit editing.
- Phase B (apply while the phone app isn't running), the same as on iOS.
- A standalone watch app (it requires the phone: `com.google.android.wearable.standalone` = false).
- A phone-side "Install on your watch" prompt (`RemoteActivityHelper`), Play Console and Codemagic setup.
- Wear OS 2 / API < 30 watches.

## Decisions

### D1. Two new Gradle modules: `:wear` and `:habitt-core`

```
android/
├── app/            phone (Flutter) — widgets, WearBridge, listener service
├── habitt-core/    pure Kotlin JVM library: WidgetSnapshot.kt (moved), WatchAction, WatchOverlay
└── wear/           Wear OS app (Compose for Wear OS)
```

`habitt-core` mirrors `HabittWidgetsCore` on iOS: no Android dependency, `org.json` as `compileOnly` (Android provides it at runtime) and `testImplementation`, JVM tests with `./gradlew :habitt-core:test`. `WidgetSnapshot.kt` moves there with its package (`com.shellz.habitt.widgets`) unchanged, so the Glance widgets only gain a module dependency. Its existing test moves with it. The watch code lives in `com.shellz.habitt.watch`.

Alternatives: pointing `:wear`'s source set at `app/src/main/kotlin/.../WidgetSnapshot.kt` (Gradle source sets take directories, so it would pull in the Glance widgets too), or copying the file (two models drift). A JVM module is the Kotlin equivalent of compiling the same Swift file into two targets.

`flutter build apk/appbundle` keeps building only `:app` (plus `:habitt-core` as its dependency). The watch app is built with `./gradlew :wear:assembleDebug` / `:wear:bundleRelease` from `android/`.

### D2. Same package, same signing key, own version codes

The Data Layer only connects apps with the same application id and signing certificate. So `:wear` uses `applicationId = "com.shellz.habitt"` and reads the same `key.properties` signing configs as `:app` (debug and release). Its `versionName` comes from `pubspec.yaml`; its `versionCode` is `1_000_000 + <phone build number>` (e.g. 1000117 for 2.6.0+117), because Play needs a unique version code per artifact under one package. The manifest declares `uses-feature android.hardware.type.watch`, so Play never offers it to phones.

### D3. Phone → watch: the snapshot as one urgent DataItem

`WidgetSnapshotService` already calls `WatchSyncService.pushSnapshot(json)` after each write (only when the snapshot changed). On Android, `WearBridge` does:

```kotlin
PutDataMapRequest.create("/habitt/snapshot").apply {
  dataMap.putString("snapshot", json)
}.asPutDataRequest().setUrgent()  // → DataClient.putDataItem
```

A DataItem is latest-wins, persists in the Data Layer and syncs to the watch when it connects, which is what `updateApplicationContext` does on iOS. `setUrgent()` delivers it right away when connected, so an open watch app updates within a second or two. No separate direct message is needed (iOS needed `sendMessage` for that).

It's put unconditionally: with no watch the item just sits in the local Data Layer and costs nothing, and a watch paired later gets the latest snapshot at once. Failures (no Google Play services, e.g. Huawei phones) are caught and logged, never surfaced.

The watch reads the current item with `DataClient.getDataItems(uri)` on start (the `receivedApplicationContext` equivalent), listens with `DataClient.addListener` while the app is visible, and keeps its own copy of the last snapshot it understood in `SharedPreferences` (needed for "update needed", D8).

### D4. Watch → phone: a request with a reply, else a durable DataItem

Same action JSON as the Apple Watch (`{"watchAction": {v, id, type, habitId, day, value?, at}}`), UTF-8 bytes.

1. Find the phone: `CapabilityClient.getCapability("habitt_phone", FILTER_REACHABLE)` (the phone app declares the capability in `res/values/wear.xml`), preferring a nearby node.
2. `MessageClient.sendRequest(node, "/habitt/action", bytes)` with a ~5 s timeout. The phone's `WearableListenerService.onRequest` appends the action to its durable queue (D5) and replies `{"queued":true}`. This is the `sendMessage(replyHandler:)` equivalent and wakes the phone app's process.
3. No reachable node, an error, or no reply in time: put a DataItem `/habitt/action/<id>` (urgent) with the same JSON. The Data Layer delivers it once the devices reconnect, and it wakes the phone's listener service (`onDataChanged`), which appends it to the queue and deletes the item. This is the `transferUserInfo` equivalent.

A request that timed out may still have reached the phone, so the same action can arrive twice. That's harmless: the queue dedupes by id and `WatchSyncService.drain` drops ids it already acked. The watch also deletes its own action items once the action leaves the outbox (acked or stale), so nothing lingers.

Alternative considered: DataItems only (urgent items are fast and durable). Rejected as the primary path because the watch can't tell when the phone has the action, and every action would leave an item to clean up. `sendMessage` (fire-and-forget) is weaker than `sendRequest` since "queued for delivery" isn't "received".

### D5. Phone: `WearBridge` owns a native durable queue, Dart only peeks and removes

`WearBridge` (an `object` in `:app`) is the Android twin of `WatchBridge.swift`:

- **Queue**: a JSON array string in a private `SharedPreferences` file (`habitt_watch`), key `habitt_watch_pending_actions`, deduped by id, max 500 (oldest dropped). Every read-modify-write holds one lock and uses `commit()`, because the listener service runs on a binder thread while the channel runs on the main thread. The append is committed **before** the request is answered or Dart is told.
- **Channel** `habitt/watch`, registered in `MainActivity.configureFlutterEngine` and cleared in `cleanUpFlutterEngine`: `pushSnapshot(json)` (D3), `peekActions` → the queue JSON, `removeActions(ids)`, `drainDone` (no-op on Android; iOS uses it to end a background task).
- **Notify**: after an append, if a channel is registered, `actionsAvailable` is invoked on the main thread. Otherwise the action waits for `WatchSyncService.drain()` on the next start or resume.
- **`WearActionListenerService`** (`WearableListenerService`, manifest with `MESSAGE_RECEIVED` / `REQUEST_RECEIVED` and `DATA_CHANGED` filters for `/habitt/action` paths): `onRequest` and `onDataChanged` call `WearBridge.receive(json)`.

Dart: `WatchChannel.isAvailable` becomes iOS **or** Android. Nothing else in `WatchSyncService`, `collapseWatchActions` or `applyWatchAction` changes. Comments that say "Apple Watch" in shared code become "the watch".

### D6. When actions are applied on Android (Phase A)

| Phone app | Watch action applied |
|---|---|
| Open, or in the background with its Flutter engine alive | Immediately: the listener service runs in the app process, `actionsAvailable` drains, the snapshot is written and pushed back |
| Process not running (killed, or after reboot) | On the next app open or resume. The watch shows the change straight away (overlay) |

Android doesn't suspend a backgrounded Dart isolate the way iOS does, so the "suspended in memory" case usually just works. The cached-app freezer (Android 14+) can freeze the process again shortly after the listener service returns; the drain takes well under a second, and a missed drain only waits for the next resume (the action is durable). To verify on the emulator (task 7).

Phase B on Android would start a headless `FlutterEngine` from the listener service when no engine is attached. Same open points as iOS (`completeHabit` needs a `BuildContext`, Hive's single writer). Not built here.

### D7. Shared Kotlin watch model, ported from `WatchState.swift`

In `:habitt-core`:
- `WidgetSnapshot` gains what the watch reads: per habit `completed` and `log` (`kind`, `target`, `value`, `unit`, `step`, `healthLinked`, `watchLoggable`), `watchReadOnly`, `strings.labels` (every string by key), top-level `watchAcks`, and `peekVersion(json)`. All additive with defaults; the widgets ignore them.
- `WatchAction` (`v`, `id`, `type`, `habitId`, `day`, `value?`, `at`; `toJson()`), `WatchDates` (`dayKey`, `localTimestamp` like Dart's `toIso8601String()`), `shownDayKey(now)`.
- `WatchOverlay.prune(outbox, snapshot, shownDay)`, `apply(block, day, outbox)`, `applying(action, habit)`, `progressText`, `durationString`: line-for-line ports of the Swift functions, with the same JVM test cases as the Swift tests.

### D8. Wear OS app structure

- `WatchStore` (application-scoped): `StateFlow` of the snapshot, `updateNeeded`, outbox and `now`. Persists the last understood snapshot JSON and the outbox in `SharedPreferences`. `send(action)` appends to the outbox and runs D4. `refreshClock()` on start/resume, on every new snapshot and at `nextDayStartsAt` (a coroutine timer), pruning the outbox and deleting pruned actions' DataItems.
- Snapshot with `v` above `WidgetSnapshot.VERSION`: keep the last understood one and set `updateNeeded`, exactly like the watchOS `WatchStore`.
- Strings: `store.text(key)` = the snapshot's `labels[key]`, else the watch's own string resource. For the Android-specific texts the watch asks for the `wear*` key first (`wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody`), then its resource. Platform-neutral keys (`watchShowHabits`, `watchOfTarget`, `watchCompleteHabit`, …, `today`, list labels) are shared with the Apple Watch.
- Haptics: `HapticFeedbackConstants.CONFIRM` when a habit gets completed (check, or a logged value reaching the target); rotary detents use the system's rotary haptics.

### D9. Wear OS UI (Compose for Wear OS Material 3), mirroring the watchOS screens

The design canvas "Habitt Wear OS App" (https://claude.ai/artifact/2fupC7jodFpxo4Yegahdo3) shows each screen at 454×454 (Large Round). Black background, the snapshot's dark accent, rows `#1C1C1E`, secondary text `#A1A1A6`, track `#2C2C2E`, like the watchOS app.

- **Navigation**: `AppScaffold` + `SwipeDismissableNavHost` (swipe right to go back), `TimeText` curved at the top of every screen, `ScreenScaffold` with the scroll indicator.
- **Today list**: `ScalingLazyColumn` (rotary scrolling built in): "Today" header in the accent, the done/total bar, section labels, then rows. A row is emoji + name (+ progress text for tracked habits) and a 48 dp check target on the trailing side. Plain habits: the whole row toggles. Amount/duration and read-only habits: the row opens their screen, the check toggles. Done rows: black with the accent at 10% sweeping in from the leading edge and a 20% accent border (350 ms), like the phone card.
- **Indicator**: a Compose `Canvas` port of `HabitIndicator`: grey check-off, accent check-on, pie from 12 o'clock with a faint ring. The pie tweens 1250 ms ease-in-out, the check/pie swap scales in 300 ms.
- **Log (amount / duration)**: the progress ring follows the screen edge (Wear OS convention, and it frees the middle on a round screen), the big value in the centre (`8`, or `6m` for durations), "of 10 pages" / "of 10m" under it, and −/+ pill buttons side by side below (`−1m`/`+1m` for durations). The crown or bezel moves the value one step per detent; one absolute value is sent ~0.8 s after it settles, and on leaving the screen.
- **Read-only**: the same edge ring with the phone's progress text split into value and "of target", then a note card: the Health Connect logo with "Updates from Health Connect on your phone", or a phone icon with "Log this one on your phone" for time-of-day habits.
- **Day complete**: big accent check, "Day complete", the app's streak flame (`streak.svg` as a VectorDrawable, generated like the widgets' art) with "12 day streak", and a "Show habits" button.
- **Messages**: not synced yet (phone icon, "Open Habitt on your phone" + "Your habits show up here once it syncs."), no habits, nothing today, update needed.

The watchOS log screen draws a small ring with the buttons under it. On a round screen that pushes the buttons into the curved bottom edge, hence the edge ring. Open question 1.

### D10. Versioning: unchanged rules, both watches

Snapshot `v` and action `v` stay 1 and change only for breaking changes (`docs/watch_app.md`). The Wear app checks `peekVersion` like the watchOS app. The phone's `WatchAction.supportedVersions` covers actions from both watches. New Wear strings are additive keys. Since the Wear app is a separate install from Play (not embedded like the watchOS app), version skew between phone and watch can last longer on Android; the update-needed state and the "keep unknown action versions queued" rule already cover it.

### D11. Privacy of the Data Layer

Everything stays between the user's devices and Google Play services; there's no Habitt server. When the watch and phone are on Bluetooth or the same Wi-Fi, the Data Layer is direct. When they're apart but both online (watch on Wi-Fi or LTE), Google relays Data Layer traffic through its cloud for that account. That's the platform's own phone↔watch channel (the same one notifications and the Wear OS app use), not analytics or storage. `docs/watch_app.md` will say so plainly. Open question 2.

### D12. Emulator test setup

Install a Wear OS system image (e.g. `system-images;android-36;android-wear;arm64-v8a`, Wear OS 6, or API 34 Wear OS 5), create a Wear OS Large Round AVD, pair it with the `Pixel_9` (Play Store) phone AVD through Android Studio's Wear OS pairing assistant (it installs the Wear OS companion app on the phone). Install the phone debug build (`flutter run`) and `:wear:installDebug`, both signed with the same debug key. The doc records the commands.

## Risks / Trade-offs

- [Debug builds signed with different keys can't see each other on the Data Layer; it fails silently] → `:wear` reuses `key.properties` exactly like `:app`; the doc says so.
- [Phones without Google Play services] → `WearBridge` catches everything; the phone app behaves as before. A Wear OS watch can't pair with such a phone anyway.
- [The cached-app freezer delays a background drain] → The action is durable; it's applied on the next resume. Verified on the emulator; Phase B fixes it for good.
- [Version skew is longer than on iOS (two separate Play installs)] → Same versioning rules as iOS; additive changes only.
- [Rotary input differs (Pixel crown vs Galaxy bezel)] → Step per detent from the rotary event, tested with the emulator's rotary control; both are covered by Compose's rotary events.
- [A request times out but the phone got it → the fallback DataItem delivers it again] → Dedupe by id in the queue and against acks (existing code).
- [Moving `WidgetSnapshot.kt` breaks the Glance widgets] → Same package, module dependency, existing tests moved and run.
- [Round screens clip content] → Wear M3 list transformations and inscribed padding; the canvas shows each screen on the round frame.

## Migration Plan

No data migration. The phone side ships in a normal Android release; with no watch, the only change is a DataItem written next to the widget snapshot. The Wear OS app ships as a second bundle under the same Play listing (Wear OS form factor opt-in, screenshots, review), installable from Play on the watch. Rollback: unpublish the Wear bundle; the phone side is inert without it.

## Open Questions

Answered by the user on 2026-11-25:

1. ~~Log screen on a round screen~~ The edge-hugging ring, as in the canvas.
2. ~~Data Layer cloud relay~~ Fine; document it in `docs/watch_app.md` and in the privacy policy (`privacy.md`, published on the website), covering both watches.
3. ~~Version codes~~ `1_000_000 + phone build number`.
4. ~~Real watch~~ The user has a Wear OS watch and will test on it later; the emulator is the test bed until then.
5. Optional group last and one confirm haptic on completion, as on the Apple Watch (default kept).

Work happens on branch `wear-os-app`, based on `apple-watch-app` until PR #36 is merged, then rebased onto `main`.
