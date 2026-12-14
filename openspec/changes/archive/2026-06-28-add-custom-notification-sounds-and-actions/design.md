## Context

Habitt schedules local notifications via `awesome_notifications` (^0.10.1). All reminders today go through a single `basic_channel` registered in `main.dart`, with no sound configured and no action/tap listeners (`setListeners()` is never called). Habit reminders already carry `payload: { habit_id, notification_type:'habit' }` (`notification_service.dart`). `MaterialApp` (`main.dart:343`) has no global navigator key. Habit completion lives in `HabitProvider.completeHabit(int id, BuildContext context, StateProvider, {dayOverride})` (`habit_provider.dart:994`) and is tightly coupled to `BuildContext`, `StateProvider`, `HabitStatsProvider`, and `notifyListeners()` — it cannot run in a background isolate.

Ten stock MP3s exist in `assets/sound/` (named `universfield-*`). This change makes the app's sound configurable (global + per-habit), makes taps route to a habit, and adds a background-safe "Complete" action.

## Goals / Non-Goals

**Goals:**
- A fixed catalog of stock sounds, each with a stable key + localized display name.
- Global default sound + optional per-habit override, resolved at schedule time.
- In-app preview of sounds in the picker UI (placeholder UI acceptable for this change).
- Tap a habit notification → its details page (incl. cold start).
- "Complete" action button that works with the app closed, without corrupting streaks/stats.
- Developer doc for adding a new sound later.

**Non-Goals:**
- User-imported custom sounds (deferred; platform-hostile, possibly iOS-impossible).
- Per-sound vibration/LED customization.
- True headless completion that mutates UI state live (Option A); we use the deferred queue (Option B).
- Polished final picker visuals — placeholder UI is fine here.

## Decisions

### 1. Channel-per-sound (not per-notification sound)
Android binds sound to the `NotificationChannel`, and a channel's sound is immutable once created on-device. So we register **N channels at init**, one per catalog sound (e.g. `habit_sound_<key>`), each pointing at its `res/raw` resource. Scheduling resolves the effective sound and posts to that channel.
- *Alternative considered:* recreate/forceUpdate a single channel's sound — rejected: Android makes channel sound sticky after first creation and after any user edit; unreliable.
- *Implication:* adding a sound later = add asset + add one channel entry + add display-name key. Documented in the dev guide.

### 2. Stable key vs. display name separation
Each sound has an internal key (`sound_01`, `sound_02`, …) that drives the asset filename, the `res/raw` resource name, and the channel key — **never changes**. The user-facing label is a localized ARB string keyed off that key. Renaming labels never touches channels or stored `soundKey`s.
- The current `universfield-*` filenames are renamed to lowercase, resource-safe keys (Android `res/raw` rejects uppercase, spaces, and leading digits). Neutral sequential keys are used; the maintainer edits the localized labels later by ear.
- **Resolved rename mapping** (file → key):
  `017→sound_01`, `018→sound_02`, `023→sound_03`, `034→sound_04`, `036→sound_05`, `039→sound_06`, `046→sound_07`, `059→sound_08`, `09→sound_09`, `system-02→sound_10`.
- **Global default = `sound_05`** (the `036` file), per maintainer.

### 3. Effective sound resolution
`effectiveSoundKey(habit) = habit.soundKey ?? notificationsProvider.globalSoundKey`. `Habit.soundKey == null` means inherit. Stored on `Habit` (new `@HiveField`) and in `NotificationsProvider` (SharedPreferences). On change, reschedule the affected habit(s) so future reminders land on the new channel. The picker's "Use global default" option writes `null`.

### 4. Global navigator key for routing
Add `GlobalKey<NavigatorState>` to `MaterialApp`. In `setListeners().onActionReceivedMethod`, read `habit_id` and push the habit details route via the key. Cold start: after init, check `getInitialNotificationAction()` and defer navigation until providers + Hive are ready. Missing/unknown `habit_id` → open normally.

### 5. Complete = deferred queue (Option B), not background mutation (Option A)
The action handler runs in a **background isolate** with no Provider/BuildContext. `completeHabit` needs all of those, so the isolate cannot call it. Instead:
1. `actionType: ActionType.SilentBackgroundAction`, button key `COMPLETE`.
2. Handler writes a pending record `{habitId, date}` to local storage (SharedPreferences or a dedicated Hive box opened in the isolate) and cancels that day's reminder.
3. On app start + on resume (lifecycle observer), a drainer reads the queue and calls the real `completeHabit` for each entry, then clears them. Idempotent: skip entries whose habit/day is already complete; dedupe `{habitId, date}`.
- *Alternative (Option A):* isolate opens Hive and writes completion directly. Rejected for now — duplicates completion/streak logic, risks UI/Hive divergence, more failure modes. Queue reuses the one correct code path.
- *Trade-off:* completion isn't reflected until next open/resume. Acceptable — users typically open the app right after, and streaks/stats stay exactly correct because the real path runs.

### 6. Preview player
The channel can't preview, so use a lightweight in-app audio player (`audioplayers` or `just_audio`) to play the asset directly from `assets/sound/`. One preview at a time (stop previous on new selection). Note: this adds a dependency — pick whichever is already transitively present if any, else `audioplayers` (simpler API for short SFX).

## Risks / Trade-offs

- **Channel proliferation / settings clutter** (N sound channels show in Android system settings) → keep the catalog small (~10), give channels clear names, group them under the existing channel group.
- **Existing `basic_channel` users** already have a soundless channel; global reminders must also move to a sound channel → on init, schedule global reminders onto the resolved global channel too (not just habit reminders).
- **Background isolate storage access** (SharedPreferences/Hive from a non-UI isolate can be fragile) → prefer SharedPreferences for the tiny pending queue, or a dedicated Hive box opened fresh in the isolate; keep payload minimal (ids + ISO date string).
- **iOS action buttons** need the notification category registered with action identifiers; `SilentBackgroundAction` is more constrained on iOS → Option B does almost nothing in-isolate, which fits iOS limits; verify on a real device.
- **Cold-start race** (navigating before providers/Hive ready) → gate cold-start navigation behind the same readiness signal HomePage already waits on.
- **Hive migration** — adding `soundKey` to `Habit` requires regenerating adapters; existing habits load with `soundKey == null` (inherit) → safe default, no data migration needed.
- **Asset bytes** ship in the APK/IPA (~10 small MP3s, tens of KB each) → negligible.

## Migration Plan

1. Rename `assets/sound/*.mp3` to stable keys; update `pubspec.yaml` assets.
2. Copy renamed files into `android/app/src/main/res/raw/` and add to the iOS Xcode bundle (manual, maintainer).
3. Add `soundKey` to `Habit`; run `build_runner` to regenerate adapters.
4. Register per-sound channels + `setListeners()` + `navigatorKey` in `main.dart`.
5. Add global `soundKey` to `NotificationsProvider`; resolve channel in `notification_service.dart`.
6. Add action button + payload handling; add pending-queue service + resume drainer.
7. Add pickers + preview widget + ARB keys (appended at bottom).
8. Write the dev doc.
Rollback: feature is additive; reverting the channel resolution falls back to a default channel. No persisted-data shape is removed.

## Open Questions

- ~~Which file is the global default?~~ **Resolved:** the `036` file → key `sound_05`.
- ~~Friendly display names~~ **Resolved approach:** ship neutral sequential keys + neutral default labels; maintainer edits the localized labels later by ear (labels are ARB-only, safe to change anytime).
- **Preview dependency** — confirm `audioplayers` vs `just_audio` (or an already-present package).
- **iOS bundling** — confirm the maintainer will add the sound files to the Xcode target (Claude can't do this step).
