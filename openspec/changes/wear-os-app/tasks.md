## 0. Before starting

- [x] 0.1 User reviews the design (canvas "Habitt Wear OS App" and the Open Questions in design.md) and answers them
- [x] 0.2 Branch `wear-os-app` (worktree `.claude/worktrees/wear-os-app`), based on `apple-watch-app`; rebase onto `main` once PR #36 is merged

## 1. Shared Kotlin core (`:habitt-core`)

- [x] 1.1 Create the pure Kotlin JVM module `android/habitt-core` (Kotlin JVM plugin 2.3.0, JVM 17, `org.json` compileOnly + test), include it in `settings.gradle.kts`, make `:app` depend on it
- [x] 1.2 Move `WidgetSnapshot.kt` (package unchanged) and `WidgetSnapshotTest.kt` into it; check the Glance widgets still build and the test passes
- [x] 1.3 Add the watch fields: per-habit `completed` and `log` (`kind`, `target`, `value`, `unit`, `step`, `healthLinked`, `watchLoggable`), `watchReadOnly`, `strings.labels`, `watchAcks`, `peekVersion`
- [x] 1.4 Port `WatchState.swift`: `WatchAction` (+ JSON), `WatchDates`, `shownDayKey`, `WatchOverlay` (`prune`, `apply`, `applying`, `progressText`, `durationString`)
- [x] 1.5 JVM tests mirroring the Swift tests: decoding old/new snapshots, peekVersion, overlay complete/uncomplete/setAmount reaching target/setDuration, ack and day-change pruning, duration strings

## 2. Dart and strings

- [x] 2.1 Add `wearOpenOnPhone`, `wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody` at the bottom of every ARB file (en, bs, de, es, fr, it, pt, tr), regenerate l10n
- [x] 2.2 `WidgetSnapshotBuilder`: add `wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody` to `strings`; extend `widget_snapshot_builder_test.dart`
- [x] 2.3 `WatchChannel.isAvailable` covers Android; make shared comments platform-neutral; extend `watch_action_queue_test.dart` / service tests as needed
- [x] 2.4 Extend `tool/gen_android_widget_strings.dart` (or a sibling tool) to write `android/wear/src/main/res/values[-<lang>]/wear_strings.xml` for the watch's own strings and list labels
- [x] 2.5 Generate the watch art: `streak.svg` → VectorDrawable in `:wear` (extend `tool/svg_to_vector_drawable.dart`), Health Connect logo from `assets/images/widget-images/health-connect.png`

## 3. Android phone side (`:app`)

- [x] 3.1 Add `play-services-wearable` and `kotlinx-coroutines-play-services`; declare the `habitt_phone` capability in `res/values/wear.xml`
- [x] 3.2 `WearBridge`: durable queue (private prefs, lock + commit, dedupe, max 500), `receive(json)`, channel handler (`pushSnapshot`, `peekActions`, `removeActions`, `drainDone`), `actionsAvailable` on the main thread when a channel is registered
- [x] 3.3 `pushSnapshot`: urgent `/habitt/snapshot` DataItem, all errors caught
- [x] 3.4 `WearActionListenerService` in the manifest: `onRequest` (queue, then reply `{"queued":true}`) and `onDataChanged` for `/habitt/action/*` (queue, then delete the item)
- [x] 3.5 Register/clear the channel in `MainActivity.configureFlutterEngine` / `cleanUpFlutterEngine`
- [x] 3.6 JVM test for the queue logic (dedupe, cap, remove): pure `ActionQueue` in `:habitt-core`

## 4. Wear OS module (`:wear`)

- [x] 4.1 Create `android/wear`: application id `com.shellz.habitt`, minSdk 30, compile/target 36, Compose for Wear OS Material 3, `uses-feature android.hardware.type.watch`, `standalone` false, `habitt_watch` capability, versionName from `pubspec.yaml`, versionCode `1_000_000 + build`, signing from `key.properties` like `:app`
- [x] 4.2 App icon (round launcher from the app's icon assets)
- [x] 4.3 `WatchStore`: persisted snapshot + outbox, read `/habitt/snapshot` on start, `DataClient` listener while started, version check / update needed, `refreshClock` with a day-boundary timer, prune + delete fallback items
- [x] 4.4 Sending: `habitt_phone` capability lookup, `sendRequest` with ~5 s timeout, fallback `/habitt/action/<id>` urgent DataItem

## 5. Wear OS UI

- [x] 5.1 App scaffold: `AppScaffold`, `SwipeDismissableNavHost`, `TimeText`, accent from the snapshot
- [x] 5.2 `HabitIndicator` Canvas port (check-off, check-on, pie + faint ring; 1250 ms pie tween, 300 ms scale swap)
- [x] 5.3 Today list per the canvas: header, done/total bar, sections, rows (emoji, name, progress text), check target, done-row tint animation, rotary scrolling
- [x] 5.4 Complete/uncomplete with confirm haptic; row taps open the log or read-only screen
- [x] 5.5 Log screen: edge ring, value, "of target", −/+ (or −1m/+1m), rotary one step per detent, 0.8 s debounce, flush on leave, follow incoming values when idle
- [x] 5.6 Read-only screen with the Health Connect / phone note
- [x] 5.7 Day complete (streak flame + count, Show habits) and message states (not synced, no habits, nothing today, update needed)

## 6. Docs

- [x] 6.1 `docs/watch_app.md`: Wear OS section (architecture, Data Layer paths, queue, when applied, privacy/cloud relay, building, emulator pairing, versioning for both watches, code table)
- [x] 6.2 `docs/home_widgets.md`: the snapshot model now lives in `:habitt-core`; new snapshot strings
- [x] 6.3 `CLAUDE.md`: the Watch section mentions Wear OS and the new modules
- [x] 6.4 `privacy.md`: smartwatch apps (Apple Watch and Wear OS), including the Data Layer's cloud relay through Google Play services

## 7. Verify

- [x] 7.1 `./gradlew :habitt-core:test :app:testDebugUnitTest :wear:assembleDebug`, `flutter analyze`, `flutter test`, `flutter build apk --debug`
- [x] 7.2 Wear OS emulator (install a Wear OS system image, ask first) paired with the `Pixel_9` phone emulator: snapshot reaches the watch; complete/uncomplete, log amount and duration with rotary; phone app foreground, background and killed; watch disconnected then reconnected (fallback item); theme and language change; day complete
  - Done 2026-11-26. All passed. A true radio disconnect can't be simulated between emulators (the link survives removing the port forward and airplane mode); the fallback item was covered with the phone app absent (delivered and applied on reinstall), and a stale link recovered and synced the newer snapshot. Fixes from this run: one rotary step per bezel/detent click (was 3), the list opens with "Today" at the top, and `peekActions` sweeps leftover `/habitt/action/` items (missed change events while the phone app was being installed).
- [ ] 7.3 Ask the user whether they have a Wear OS watch to test on; if so, they test (not done by Claude)
