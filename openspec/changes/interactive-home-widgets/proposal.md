## Why

Home screen widgets (shipped in 2.6.0) are currently read-only: tapping a habit in **Up next** launches the app instead of letting you tick it off right on the home screen, and tapping the **Today ring** unexpectedly opens the Log progress dialog for an unfinished habit instead of opening the home page. The watch apps already built the exact shared action queue, optimistic overlay, and acknowledgment loop needed to apply changes made outside the app safely without losing them, so making Up next interactive and cleaning up widget tap routing on both iOS and Android can reuse that proven foundation.

## What Changes

- **Interactive Up next widget (iOS 17+ and Android):**
  - Tapping the trailing indicator on a completable habit (checkbox, amount, or duration without Health sync) toggles it in place without opening the app: `todo` or `partial` marks it complete (100% of today's goal), and `done` un-completes it back to `0`.
  - Health-linked and time-of-day habits stay read-only on the widget so manual taps cannot override Health sync or log a bogus time: when they have no progress (`todo`) they show a subtle trailing right arrow instead of an unchecked checkmark; when partially logged they show the progress pie; when done they show the filled accent check. Tapping anywhere on a read-only row opens the habit's details page.
  - On iOS 15–16 (where interactive WidgetKit intents are unavailable), Up next gracefully falls back to opening the habit's details page on tap.
- **Immediate widget UI updates + durable queueing:**
  - Tapping a checkmark immediately appends a `WatchAction` (`complete` / `uncomplete`, carrying the exact `dayKey`) to the durable native phone queue and the widget overlay outbox, then reloads all four widgets at once.
  - All widgets render through the shared overlay (`WatchOverlay`), extended to recompute `upNext` (row order, section rollover, and "Day complete"), `Today ring` (`done`/`total`/segments/perfect check), and `today`'s streak display (`count`, `perfectToday`, `health`, and today's week marker) immediately without waiting for Flutter.
  - If the app is running (foreground, or still executing in the background, e.g. inside a background task), it drains and saves immediately. A suspended iOS app cannot run code, so it drains on its next resume; on Android the drain runs whenever the Flutter engine is attached. If the app was fully terminated, the action stays durably queued (surviving reboots and midnight rollovers) and is applied to its exact recorded day the next time Habitt opens. Once applied and acknowledged in `watchAcks`, the widget outbox prunes the action cleanly with no flicker.
- **Widget tap routing:**
  - **Today ring** always opens the home page (`habitt://widget/home`), fixing the current behavior where it opens Log progress for the first unfinished habit.
  - **Streak** and **Streak week** continue to open the home page.
  - **Up next** habit rows (body area for interactive rows, full row for read-only rows and iOS 15–16) **always** open that habit's details page (`habitt://widget/details?habit=<id>`), regardless of habit type or progress state. Tapping the Streak tile or empty/end states still opens the home page.
  - Legacy `habitt://widget/log?habit=<id>` URIs remain parsed for upgrade compatibility.
- **iOS cross-process queue sharing:**
  - Share the pending action store safely between the `HabittWidgets` extension and `Runner` (`WatchBridge`) inside the `group.com.shellz.habitt` App Group container using file coordination, and notify the running host app via a Darwin notification when a widget queues an action.
- **Docs & tests:**
  - Update `docs/home_widgets.md` and `docs/watch_app.md` (noting that the action queue and `watchAcks` now serve both watch apps and home screen widgets).
  - Add unit tests in Dart (`WidgetLaunchHandler`, `NotificationActionHandler` details routing), Swift (`HabittWidgetsCore`: overlay `upNext`, `streak`, and `week` recomputation + shared store), and Kotlin (`:habitt-core`: matching overlay recomputation).

Out of scope: headless background Flutter execution when the app is fully terminated (Phase B), inline `+1` / amount pickers in widgets, interactive actions on Streak / Streak week / Today ring widgets, Lock Screen widgets, or new widget sizes.

## Capabilities

### New Capabilities
- `widget-interactivity`: In-place complete and un-complete actions on the Up next widget (iOS 17+ and Android), read-only arrow/pie/check behavior for Health-linked and time-of-day habits, durable action queueing, and real-time optimistic overlay updates across all four home screen widgets.
- `widget-tap-routing`: Home screen widget tap destinations — Today ring, Streak, and Streak week opening the home page, and Up next habit rows always opening the habit's details page.

### Modified Capabilities
<!-- None in openspec/specs/. Home screen widget specs were not previously archived there. -->

## Impact

- **Dart:**
  - `lib/services/widget_launch_handler.dart`: add `/details?habit=<id>` route (`WidgetLaunchDetails`) calling `NotificationActionHandler.openHabitDetails`.
  - `lib/services/notification_action_handler.dart`: expose `openHabitDetails(habitId, day: today)` that always opens `HabitDetailsPage` (reusing cold-start replay, `selectedDate`, and stack reconciliation).
  - `lib/services/watch_sync_service.dart` / `lib/services/widget_snapshot_service.dart`: no protocol break (`v` stays 1); `WatchSyncService` drains widget-queued actions through the exact same `applyWatchAction` + `watchAcks` pipeline.
- **iOS (`ios/HabittWidgetsCore`, `ios/HabittWidgets`, `ios/Runner`):**
  - `HabittWidgetsCore`: extend `WatchOverlay` to recompute `upNext`, `streak` (perfect transition), and `week` (today's marker); add a self-contained (raw JSON, Foundation only) file-coordinated App Group action/outbox store (`WidgetActionStore`) compiled into both `Runner` and `HabittWidgets`. `WatchState.swift` (which depends on `WidgetSnapshot.swift`) is added to `HabittWidgets` only.
  - `HabittWidgets`: new `@available(iOS 17.0, *)` `ToggleHabitIntent` (`AppIntent`, `isDiscoverable = false` so it never shows up in Shortcuts / Siri, carrying the habit id and the day the row was drawn for), `AppIntents` weak-linked so the extension still loads on iOS 15.6–16, interactive trailing button + read-only chevron asset (`icon_chevron`) in `UpNextWidget`, `TodayRingWidget` switched to `WidgetLinks.home`, `HabittProvider` applies the widget outbox overlay on every timeline build.
  - `Runner` (`WatchBridge.swift`): reads/removes queued widget actions alongside watch actions, migrates/merges seamlessly, listens for Darwin notification from the widget extension to trigger immediate drain when alive.
- **Android (`android/habitt-core`, `android/app`):**
  - `:habitt-core`: extend `WatchOverlay` to match Swift (`upNext`, `streak`, `week`).
  - `android/app/.../widgets/`: new `ToggleHabitAction` (`ActionCallback`) that enqueues via `WearBridge.receive`, appends to the widget outbox, and updates all four `GlanceAppWidget`s; `HabittWidget` base applies the overlay on render; `UpNextWidget` splits row body (`details`) and trailing indicator (`ToggleHabitAction` or read-only arrow drawable `widget_chevron`); `TodayRingWidget` switched to `WidgetLinks.home`.
  - `android/app/proguard-rules.pro`: keep `ToggleHabitAction` so R8 does not strip or merge the Glance `ActionCallback`.
- **No Hive or data model migration. No new pub/Gradle/CocoaPods dependencies.**
