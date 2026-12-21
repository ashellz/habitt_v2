## Context

Habitt's four home screen widgets (Streak, Streak week, Today ring, Up next) on iOS (WidgetKit / SwiftUI, deployment target 15.6) and Android (Jetpack Glance 1.2.0) currently render a precomputed JSON snapshot (`habitt_snapshot`, `v` 1) written by `WidgetSnapshotService`. Because Hive lives in Flutter's main isolate, the native widgets contain no scheduling or Hive logic.

The Apple Watch (`ios/HabittWatch`) and Wear OS (`android/wear`) apps subsequently added a platform-neutral external-action contract (`docs/watch_app.md`):
- Absolute `WatchAction` JSON messages (`v` 1: `complete`, `uncomplete`, `setAmount`, `setDuration`, carrying `id`, `habitId`, `day`, `at`).
- Native durable phone queues (`WatchBridge.swift` on iOS, `WearBridge.kt` on Android) exposed over the `habitt/watch` MethodChannel (`peekActions`, `removeActions`, `actionsAvailable`, `drainDone`).
- `WatchSyncService` in Dart, which deduplicates, collapses to the newest action per `(habitId, day)`, applies silently via `HabitProvider.applyWatchAction`, records the last 50 acknowledged ids in `watchAcks`, and triggers a snapshot rewrite.
- Shared pure native models (`ios/HabittWidgetsCore` in Swift, `android/habitt-core` in Kotlin) containing `WidgetSnapshot`, `WatchAction`, and `WatchOverlay`, already compiled into the widgets and unit tested.

## Goals / Non-Goals

**Goals:**
- Let users complete and un-complete completable habits directly from the Up next widget on iOS 17+ and Android without opening the app.
- Show Health-linked and time-of-day habits as read-only on Up next (right arrow when `todo`, pie when `partial`, check when `done`) so tapping anywhere opens the habit's details page.
- Update all four widgets immediately on tap with zero flicker when Flutter confirms the action.
- Guarantee widget actions are durably queued and never lost across process termination, reboots, or midnight day rollovers.
- Route Today ring, Streak, and Streak week taps to the home page, and Up next row taps always to the habit's details page.
- Keep snapshot schema `v` at `1` and reuse the existing Watch action pipeline.

**Non-Goals:**
- Headless background Flutter execution when the app is fully terminated (Phase B). If the app is terminated, actions apply on next app open; if alive in memory, they apply right away.
- Inline amount/duration pickers or `+1` buttons in widgets.
- Interactive controls on Streak, Streak week, or Today ring widgets.
- Changing Apple Watch or Wear OS app UX.

## Decisions

### D1. Reuse `WatchAction` / `WatchSyncService` with snapshot `v` = 1
Widget taps emit standard `v` 1 `WatchAction` objects (`type: "complete"` or `"uncomplete"`, `habitId`, `day: shownDayKey`, `at: localTimestamp`, UUID `id`).

**Why:** `WatchSyncService` and `HabitProvider.applyWatchAction` already handle silent completion/un-completion on the exact recorded `day`, Health/time-of-day guards, deduplication, last-write-wins collapsing per `(habitId, day)`, and `watchAcks` feedback in the snapshot. Every snapshot field widgets need (`completed`, `log.kind`, `log.healthLinked`, `log.target`, `log.value`, `log.unit`, `watchAcks`, and localized section labels `anyTime`/`morning`/`afternoon`/`evening`) is already present in `v` 1 snapshots.

**Alternative considered:** Using `home_widget`'s background Dart callback (`registerInteractivityCallback`) to open Hive in a background isolate. Rejected because Hive is single-writer (risks corruption if the UI engine starts concurrently), `HabitProvider.completeHabit` currently depends on `BuildContext`, and iOS background execution budgets make it fragile compared to the proven Watch action queue.

### D2. Separate durable phone action queue and widget UI outbox
Each widget tap writes the same `WatchAction` to two small native stores:
1. **Phone action queue** — durable store drained and deleted by `WatchSyncService` (`peekActions` / `removeActions`). Actions remain here across reboots and midnight until Habitt applies them to their exact `day`.
2. **Widget UI outbox** — optimistic display list read by widgets on every render and pruned solely via `WatchOverlay.prune(outbox, snapshot, shownDay)` (drops an entry only when its `id` appears in `snapshot.watchAcks` or `day != shownDay`).

**Why:** When Flutter drains the phone queue while alive, `WatchSyncService` calls `removeActions` ~400 ms before `WidgetSnapshotService` finishes writing the updated snapshot with `watchAcks`. If widgets rendered directly from the phone queue, any redraw in that window would flicker the habit back to its old state. Keeping a separate `watchAcks`-pruned outbox mirrors `WatchStore` on Apple Watch and Wear OS, prevents flicker completely, and lets widgets roll cleanly to tomorrow at midnight while yesterday's unapplied action stays intact in the phone queue.

### D3. iOS cross-process storage (`WidgetActionStore`) and Darwin wake-up
On iOS, `HabittWidgets` (extension) and `Runner` (host app) are separate processes sharing only the App Group `group.com.shellz.habitt`. `WatchBridge` currently keeps Apple Watch actions in `UserDefaults.standard`.

- Add a self-contained, Foundation-only `WidgetActionStore` in `HabittWidgetsCore` (compiled into both `Runner` and `HabittWidgets`; it works on raw JSON action dictionaries so it does not depend on `WidgetSnapshot.swift` / `WatchState.swift`, which only the extension compiles) managing two JSON files in the App Group container (`widget_pending_actions.json` and `widget_outbox.json`), guarded by `NSFileCoordinator` so cross-process append and remove never race or corrupt JSON. Both are capped like the watch stores: pending at 500 (oldest dropped), outbox at `WatchOverlay.maxOutbox` (100); entries are deduplicated by `id`.
- `WatchBridge` leaves its existing `UserDefaults.standard` queue untouched for watch actions (zero migration risk for in-flight watch taps), merges `WidgetActionStore.peekPending()` in `peekActions`, and removes acknowledged IDs from both stores in `removeActions`.
- After `ToggleHabitIntent.perform()` writes the action and calls `WidgetCenter.shared.reloadAllTimelines()`, it posts a Darwin notification (`com.shellz.habitt.widgetActionsAvailable`) via `CFNotificationCenterGetDarwinNotifyCenter()`. `WatchBridge` observes it in `activate()` / `didFinishLaunching`: if the host app is running (foreground, or executing in the background), it starts a short background task and calls `actionsAvailable` on the Dart channel to drain immediately. A suspended app runs no code, so it drains on its next resume (`WatchSyncService` drains on resume); a terminated app drains on next launch.
- `ToggleHabitIntent` is guarded with `@available(iOS 17.0, *)` (`openAppWhenRun = false`, `isDiscoverable = false` so it is not offered in Shortcuts / Siri / Spotlight as a habit-toggling automation), living in `HabittWidgets` so the iOS 15.6 deployment target remains intact. `AppIntents.framework` does not exist on iOS 15, so `HabittWidgets` links it weakly (`-weak_framework AppIntents`); a strong link would stop the extension from loading on iOS 15.6 and blank every widget.
- The intent carries `habitId` and `day` (the day key the row was drawn for). `perform()` recomputes the toggle direction from the latest snapshot + outbox, and drops the tap (only reloading the widgets) when `day` is no longer the shown day, so a widget still showing yesterday after midnight can never complete a habit on the wrong day.

**Alternative considered:** Sharing one `UserDefaults(suiteName:)` key between Runner and extension. Rejected because cross-process read-modify-write on a single `UserDefaults` array key has no cross-process lock and can drop an append during concurrent removal.

### D4. Android Glance `ActionCallback` (`ToggleHabitAction`)
On Android, Glance `ActionCallback` runs inside the main app process (`com.shellz.habitt`), so it shares `Context` and `WearBridge` directly:
- `ToggleHabitAction : ActionCallback` receives `habitId` (`Long`) and `day` (`String`, the day key the row was drawn for) via `ActionParameters`; a tap whose `day` is no longer the shown day is dropped (widgets are only redrawn).
- Inside `onAction`, it reads the current snapshot + `WidgetOutboxStore` (synchronized `SharedPreferences` file `habitt_widget_outbox`), computes the current overlaid state of `habitId` for `shownDay`, ignores read-only or missing habits, and picks `COMPLETE` (if `todo` or `partial`) or `UNCOMPLETE` (if `done`). Computing the toggle direction at execution time prevents stale intent payloads if the user taps twice quickly before Glance finishes redrawing.
- It commits the `WatchAction` to `WidgetOutboxStore`, calls `WearBridge.receive(context, action.message())` (which commits to `habitt_watch` and signals Dart if Flutter is running), and calls `updateAll(context)` on `UpNextWidget`, `TodayRingWidget`, `StreakWidget`, and `StreakWeekWidget`.
- `HabittWidget.provideGlance` reads the snapshot **and the outbox inside `provideContent`** (as the snapshot is read today, so a Glance session that stays alive between updates still recomposes with fresh data), filters it with `WatchOverlay.prune` for display only (no writes during composition), applies it via `WatchOverlay.applyForWidgets`, and passes the overlaid `DayBlock` to `Content`. The persisted outbox is pruned when `ToggleHabitAction` appends. The outbox is capped at `WatchOverlay.MAX_OUTBOX`.
- `android/app/proguard-rules.pro` keeps `ToggleHabitAction` (and all `ActionCallback` subclasses under `com.shellz.habitt.widgets.**`) so R8 never strips or merges it.

### D5. Extending `WatchOverlay` for widget surfaces (`upNext`, `streak`, `week`)
Both `ios/HabittWidgetsCore/.../WatchState.swift` and `android/habitt-core/.../watch/WatchState.kt` gain a pure helper (e.g., `WatchOverlay.applyForWidgets(block, day, strings, outbox)`) layered on top of existing `WatchOverlay.apply`:
1. Applies habit completion/progress overrides and recounts `done`, `total`, `perfect` (existing `WatchOverlay.apply`).
2. Recomputes `upNext` for `morning`, `afternoon`, and `evening` using the exact same rules as `WidgetSnapshotBuilder._upNext`:
   - If `perfect` is `true`, all three sections become `null` ("Day complete").
   - Otherwise, for each part `P`, scan `[P, anyTime, later parts, earlier parts]` for the first category with an unfinished non-optional habit, keep up to 3 rows in app order dropping the first `done` habit (else the last row) until 3 remain, and label the section from `strings` (`anyTime`, `morning`, `afternoon`, `evening`; an older snapshot without those labels keeps the snapshot section's own label, else the part's name). Icon: `anyTime` for Any time, else the part key.
   - Skipped habits count as `done` (as in the builder); un-completing one un-skips it in the app (`completeHabit` resets a skipped habit to 0), which matches the overlay's `todo`.
3. Reconciles `streak` and today's `week` entry for `today`'s block:
   - If `!block.streak.perfectToday && out.perfect`, bump `streak.count += 1`, set `perfectToday = true`, set `health = healthy`, and mark the last `week` entry as `perfect` (`progress = 1.0`).
   - Otherwise, if `!out.perfect` and the last `week` entry is `today` or `partial`, update its `progress` to `out.dayProgress`.

The existing `WatchOverlay.apply(block, day, outbox)` signature stays unchanged for Apple Watch and Wear OS.

### D6. Up next row split tap targets and read-only arrow visual
- **Completable row (`!habit.watchReadOnly`):**
  - Leading region (emoji disc + name + optional progress text, expanding to fill remaining width) links to `habitt://widget/details?habit=<id>`.
  - Trailing region (full row height × ~36–40 pt/dp wide, containing the 22–24 pt/dp indicator) triggers `ToggleHabitIntent(habitId:)` on iOS 17+ and `ToggleHabitAction` on Android.
  - On iOS 15–16, the full row links to `habitt://widget/details?habit=<id>`.
- **Read-only row (`habit.watchReadOnly`: `log.healthLinked || log.kind == .timeOfDay`):**
  - Full row links to `habitt://widget/details?habit=<id>`.
  - Indicator shows: `done` → filled accent check; `partial` → progress pie; `todo` → subtle right chevron (`icon_chevron` template asset on iOS, `widget_chevron` vector mask tinted `offCheck` on Android) centered in the same indicator slot so row alignment stays uniform.
- **Tinted mode (iOS 18+):** the chevron uses `palette.offCheck` / `palette.upSub` consistently with the unchecked indicator.

### D7. Tap routing in Dart (`WidgetLaunchHandler` & `NotificationActionHandler`)
- Add `habitt://widget/details?habit=<id>` → `WidgetLaunchDetails(habitId)` in `WidgetLaunchHandler`.
- Add `NotificationActionHandler.openHabitDetails(int habitId, {DateTime? day})`:
  - Uses the existing cold-start pending route mechanism (adding a `bool _pendingHabitForceDetails` flag alongside `_pendingHabitRoute` / `_pendingHabitDay`).
  - Waits for `habitProvider.isInitialized`, sets `selectedDate` to `day`, and invokes `_openDetails(liveNav, habitId)` unconditionally (bypassing `_logProgressTypeFor`).
- Switch `TodayRingWidget` on both iOS and Android to always use `WidgetLinks.home`.
- Keep `habitt://widget/log?habit=<id>` parsed in `WidgetLaunchHandler` for backward compatibility with stale intents during upgrade.

## Risks / Trade-offs

- **[App terminated: reminders and Habitt Sync wait until next open]** → Accepted for this phase (same trade-off as the Watch apps and notification "Complete" button). All four home screen widgets update immediately via the overlay, and the action is durably saved so it is never lost.
- **[Streak count when un-completing from a previously perfect day]** → Up next hides individual rows and shows "Day complete" whenever `perfect` is `true`, so a user cannot un-complete from the widget once the day is already perfect; the streak transition in the widget overlay is therefore strictly `false → true` (`count + 1`), avoiding any ambiguity about whether yesterday's streak was healthy/fading/critical.
- **[Up next streak tile / Streak card text line on newly perfect day]** → When `perfect` flips `false → true` while the app is closed, the card shows the incremented count, healthy mood, and perfect badge; the encouragement subtitle stays as-is until the app opens and rewrites the snapshot. Minor and self-correcting on open.
- **[iOS 15.6 deployment target with `AppIntents` framework]** → Guard all `AppIntents` types and `Button(intent:)` calls with `@available(iOS 17.0, *)` and weak-link `AppIntents` if needed in `HabittWidgets` build settings; verify by building the `HabittWidgets` target cleanly with Xcode.
- **[Android Glance `updateAll` after tap]** → Updating all four `GlanceAppWidget`s runs in the same coroutine inside `ToggleHabitAction.onAction`; wrap each widget's `updateAll` independently so a failure or absence of one widget kind never blocks updating the others.
- **[Android widget picker previews]** → If the chevron only appears on read-only todo rows and the row layout itself doesn't change visually, existing picker previews stay accurate; recapture only if visual alignment changes.
