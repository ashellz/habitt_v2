## 1. Sound assets & catalog

- [x] 1.1 Global default resolved = `036` file → key `sound_05`. Display names ship neutral; maintainer edits ARB labels later by ear
- [x] 1.2 Rename `assets/sound/universfield-*.mp3` to sequential keys: `017→sound_01.mp3`, `018→sound_02.mp3`, `023→sound_03.mp3`, `034→sound_04.mp3`, `036→sound_05.mp3`, `039→sound_06.mp3`, `046→sound_07.mp3`, `059→sound_08.mp3`, `09→sound_09.mp3`, `system-02→sound_10.mp3`
- [x] 1.3 Update `pubspec.yaml` assets to include `assets/sound/`
- [x] 1.4 Copy renamed files into `android/app/src/main/res/raw/` (lowercase names) — **maintainer/Claude**
- [ ] 1.5 Add renamed files to the iOS Xcode bundle/target — **maintainer (manual, Claude cannot do this)**
- [x] 1.6 Define a single source-of-truth sound catalog (key → asset path → channel key) in Dart, e.g. `lib/services/notification_sounds.dart`

## 2. Data model & persistence

- [x] 2.1 Add nullable `soundKey` `@HiveField` to `Habit` (null = inherit global)
- [x] 2.2 Run `flutter pub run build_runner build --delete-conflicting-outputs` to regenerate adapters
- [x] 2.3 Add global `soundKey` (default from 1.1) to `NotificationsProvider`, persisted via SharedPreferences with getter/setter + `notifyListeners()`
- [x] 2.4 Add `effectiveSoundKey(habit)` helper resolving `habit.soundKey ?? global` with fallback to the default key

## 3. Channels & scheduling

- [x] 3.1 In `main.dart`, register one `NotificationChannel` per catalog sound (`habit_sound_<key>`) pointing at its `res/raw` resource, under the existing channel group
- [x] 3.2 In `notification_service.dart`, replace hardcoded `channelKey: 'basic_channel'` for habit reminders with the channel for the habit's effective sound
- [x] 3.3 Route global/period reminders (`_schedulePeriodNotifications`) onto the global sound's channel too
- [x] 3.4 Reschedule a habit's reminders when its `soundKey` changes; reschedule inheriting habits when the global default changes

## 4. Tap → habit details routing

- [x] 4.1 Add `GlobalKey<NavigatorState> navigatorKey` and pass it to `MaterialApp` (`main.dart:343`)
- [x] 4.2 Call `AwesomeNotifications().setListeners(onActionReceivedMethod: ...)` after `initialize()`
- [x] 4.3 In the handler, read `habit_id`; if it's a body tap, navigate to the habit details page via `navigatorKey`
- [x] 4.4 Handle cold start with `getInitialNotificationAction()`, deferring navigation until providers + Hive are ready (reuse HomePage readiness signal)
- [x] 4.5 Handle missing/unknown `habit_id` gracefully (open default screen, no error)

## 5. "Complete" action (Option B deferred queue)

- [x] 5.1 Add a `NotificationActionButton` (key `COMPLETE`, `ActionType.SilentBackgroundAction`) to habit reminders in `notification_service.dart`
- [ ] 5.2 Register the iOS notification category with the `COMPLETE` action identifier
- [x] 5.3 Create a pending-completion queue service (`{habitId, isoDate}` in SharedPreferences or a dedicated Hive box), with idempotent enqueue (dedupe `{habitId, date}`)
- [x] 5.4 In the background action handler, on `COMPLETE`: enqueue pending completion and cancel that habit's reminder for that day (`cancelHabitNotificationsForDay`)
- [x] 5.5 Add an app-start + lifecycle (resume) drainer that applies each pending entry through `HabitProvider.completeHabit`, skips already-complete entries, then clears the queue
- [x] 5.6 Ensure the background `@pragma('vm:entry-point')` handler is correctly registered for release/AOT builds

## 6. Selection UI & preview

- [x] 6.1 Add an in-app preview player (confirm `audioplayers` vs `just_audio`) that plays a catalog sound from assets, one preview at a time
- [x] 6.2 Build a shared sound-picker widget (list of catalog sounds + preview-on-select) under `widgets/<page>/`
- [x] 6.3 Add a global sound picker (placeholder UI) to `notification_settings_page.dart`, bound to the provider global `soundKey`
- [x] 6.4 Add a per-habit sound picker to habit details with a "Use global default" option that writes `null`
- [x] 6.5 Add ARB keys for sound display names and picker labels at the **bottom** of the ARB file; run `flutter gen-l10n`

## 7. Documentation

- [x] 7.1 Write a developer guide "Adding a notification sound" (asset naming rules, `res/raw` + iOS bundle steps, catalog entry, channel registration, ARB label) and link it from `CLAUDE.md`

## 8. Verification

- [x] 8.1 `flutter analyze` clean; existing tests pass
- [ ] 8.2 Manual: global sound applies; per-habit override and inherit both work; preview plays
- [ ] 8.3 Manual: tap notification opens correct habit (foreground, background, cold start)
- [ ] 8.4 Manual: "Complete" with app closed → habit completes with correct streak/stats on next open; duplicate/already-complete presses are no-ops
- [ ] 8.5 Verify on a real iOS device (action button + sound channels behave)
