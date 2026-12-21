## 1. Dart Tap Routing

- [x] 1.1 Add `NotificationActionHandler.openHabitDetails(int habitId, {DateTime? day})` that waits for `HabitProvider.isInitialized`, sets `selectedDate` to `day`, and navigates directly to `HabitDetailsPage` (supporting cold-start replay via `_pendingHabitForceDetails` and stack reconciliation)
- [x] 1.2 Add `WidgetLaunchDetails` and `/details?habit=<id>` parsing to `WidgetLaunchHandler` (routing to `openHabitDetails`, keeping `/log` intact for upgrade compatibility)
- [x] 1.3 Add unit tests in `test/services/widget_launch_handler_test.dart` for `/details` (valid id, missing/invalid id fallback to home, legacy `/log` compatibility) and verify details routing behavior

## 2. Shared Native Models & Overlay (Swift + Kotlin)

- [x] 2.1 Extend `WatchOverlay` in `ios/HabittWidgetsCore/Sources/HabittWidgetsCore/WatchState.swift` with `applyForWidgets(block:day:strings:outbox:)` that recomputes `upNext` (section priority, max 3 rows dropping done first, Day complete when perfect) and reconciles today's `streak` (`count`, `perfectToday`, `health`) and today's `week` marker
- [x] 2.2 Add `WidgetLinks.details(_ habitId: Int64)` in `ios/HabittWidgetsCore/Sources/HabittWidgetsCore/WidgetSnapshot.swift`
- [x] 2.3 Add `WidgetActionStore` (file-coordinated JSON storage in the `group.com.shellz.habitt` App Group container for `widget_pending_actions.json` and `widget_outbox.json`) in `ios/HabittWidgetsCore/Sources/HabittWidgetsCore/`
- [x] 2.4 Add Swift unit tests in `ios/HabittWidgetsCore/Tests/HabittWidgetsCoreTests/` covering `applyForWidgets` (complete, uncomplete, partial → complete, section rollover, >3 rows dropping done first, Day complete + streak/week update, midnight rollover keeping queue intact), `WidgetLinks.details`, and `WidgetActionStore` append/peek/remove/prune
- [x] 2.5 Mirror `WatchOverlay.applyForWidgets(block, day, strings, outbox)` in `android/habitt-core/src/main/kotlin/com/shellz/habitt/watch/WatchState.kt`
- [x] 2.6 Add matching Kotlin JVM unit tests in `android/habitt-core/src/test/` for `WatchOverlay.applyForWidgets`

## 3. iOS Widgets & Host Bridge

- [x] 3.1 In `ios/Runner.xcodeproj/project.pbxproj`: compile `WatchState.swift` and `WidgetActionStore.swift` into `HabittWidgets`, and only the self-contained `WidgetActionStore.swift` into `Runner`; add `-weak_framework AppIntents` to `HabittWidgets`' `OTHER_LDFLAGS` so the extension still loads on iOS 15.6–16
- [x] 3.2 Update `ios/Runner/WatchBridge.swift` to merge `WidgetActionStore.peekPending()` in `peekActions`, remove ids from both watch and widget stores in `removeActions`, and observe the `com.shellz.habitt.widgetActionsAvailable` Darwin notification to wake/drain Dart when the app is alive
- [x] 3.3 Update `ios/HabittWidgets/WidgetProvider.swift` so every timeline entry applies and prunes the `WidgetActionStore` outbox via `WatchOverlay.applyForWidgets`
- [x] 3.4 Add `@available(iOS 17.0, *)` `ToggleHabitIntent` (`AppIntent`, `openAppWhenRun = false`, `isDiscoverable = false`, parameters `habitId` and `day`) in `ios/HabittWidgets/` that drops the tap when `day` is no longer the shown day, reads the latest snapshot + outbox, determines `complete` vs `uncomplete` for `shownDay` (ignoring read-only and missing habits), writes to `WidgetActionStore`, posts the Darwin notification, and calls `WidgetCenter.shared.reloadAllTimelines()`
- [x] 3.5 Add the template chevron asset (`icon_chevron`) to `ios/HabittWidgets/Assets.xcassets` (via `tool/gen_ios_widget_art.dart` or directly alongside `icon_check`)
- [x] 3.6 Update `ios/HabittWidgets/UpNextWidget.swift`: split interactive rows into leading `Link(destination: WidgetLinks.details(habit.id))` and trailing `Button(intent: ToggleHabitIntent(habitId: habit.id))` on iOS 17+ (fallback to full-row details `Link` on iOS 15–16); keep read-only (`watchReadOnly`) rows as full-row details `Link`s showing `icon_chevron` when `todo`, pie when `partial`, and `AccentCheck` when `done`
- [x] 3.7 Update `ios/HabittWidgets/TodayRingWidget.swift` to always use `WidgetLinks.home`

## 4. Android Widgets (Jetpack Glance)

- [x] 4.1 Add `WidgetLinks.details(context, habitId)` and `WidgetOutboxStore` (synchronized `SharedPreferences` outbox) in `android/app/src/main/kotlin/com/shellz/habitt/widgets/WidgetUi.kt` (or a sibling file)
- [x] 4.2 Add `widget_chevron.xml` white vector drawable mask in `android/app/src/main/res/drawable/`
- [x] 4.3 Add `ToggleHabitAction` (`ActionCallback`, parameters `habitId` and `day`) in `android/app/src/main/kotlin/com/shellz/habitt/widgets/` that drops the tap when `day` is no longer the shown day, reads snapshot + outbox, computes `COMPLETE` vs `UNCOMPLETE` for `shownDay` (ignoring read-only habits), commits to `WidgetOutboxStore`, calls `WearBridge.receive(context, action.message())`, and calls `updateAll(context)` on all four `GlanceAppWidget`s
- [x] 4.4 Update `HabittWidget.provideGlance` in `android/app/src/main/kotlin/com/shellz/habitt/widgets/HabittWidgets.kt` to read `WidgetOutboxStore` inside `provideContent`, prune it for display (no writes during composition) and apply it via `WatchOverlay.applyForWidgets` on every render
- [x] 4.5 Update `UpNextWidget.HabitRow` in `HabittWidgets.kt`: split completable rows into leading details click target and trailing `ToggleHabitAction` indicator target; keep read-only (`watchReadOnly`) rows as full-row details click targets showing `widget_chevron` when `todo`, pie when `partial`, and `AccentCheck` when `done`
- [x] 4.6 Update `TodayRingWidget` in `HabittWidgets.kt` to always use `WidgetLinks.home(context)`
- [x] 4.7 Update `android/app/proguard-rules.pro` to keep `ActionCallback` subclasses under `com.shellz.habitt.widgets.**` from R8 stripping/merging

## 5. Docs & Verification

- [x] 5.1 Update `docs/home_widgets.md` (interactive Up next behavior, read-only arrow/pie/check, tap destinations including Today ring → home and Up next row → details, overlay & queue flow, ProGuard rule)
- [x] 5.2 Update `docs/watch_app.md` to note that the native action queue, `WatchOverlay`, and `watchAcks` are shared with the home screen widgets
- [x] 5.3 Run `flutter analyze`, `flutter test`, `cd ios/HabittWidgetsCore && swift test`, `cd android && ./gradlew :habitt-core:test`, and verify both iOS (`HabittWidgets` + `Runner`) and Android builds compile cleanly
