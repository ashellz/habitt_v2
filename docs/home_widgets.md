# Habitt v2 — Home Screen Widgets

## Overview

Habitt offers four home screen widgets on iOS and Android:

| Widget | Size | Shows | Tap opens |
|---|---|---|---|
| Streak | small | Perfect-days streak as an ember card (healthy, fading, critical, perfect today, dormant) | Home page |
| Streak week | small | Streak count and the last 7 days as embers | Home page |
| Today ring | small | One ring segment per habit counted today ("Beads"), done/total in the middle | Home page |
| Up next | medium | Up to three habits of the current part of the day, plus a streak tile | A row: the habit's details page. Its check (iOS 17+, Android): completes / un-completes the habit in place, see [Interactive Up next](#interactive-up-next) |

Three widgets only draw; Up next's checks are the one thing a widget can
change.

Design reference: the Claude Design canvas "Habitt Home Widgets"
(https://claude.ai/artifact/CGWtP9vUgopBYWrwkH9T9Z). Its `Flame`, `Ring`
(`variant="beads"`) and `NextList` components hold the exact colours, sizes
and states. Behaviour contract: `openspec/changes/home-widgets-readonly/`
(local only, `openspec/` is gitignored).

Widgets cannot read Hive and run while the app is closed, so **the app
precomputes everything they show** into one JSON document, the *widget
snapshot*. The native widgets (SwiftUI WidgetKit extension on iOS, Jetpack
Glance on Android) only draw it; they contain no habit, schedule or streak
logic.

```
HabitProvider ┐
StatsProvider ├─▶ WidgetSnapshotService ─▶ WidgetSnapshotBuilder.build() ─▶ JSON
ColorProvider │      (debounced, skips          (pure, unit tested)
LanguageProv. │       unchanged snapshots)
StateProvider ┘                │
                               ▼
                 home_widget: saveWidgetData('habitt_snapshot')
                 iOS: App Group group.com.shellz.habitt UserDefaults
                 Android: home_widget SharedPreferences
                               │ updateWidget(each kind)
                               ▼
                     native widgets redraw
```

## Code

| File | Role |
|---|---|
| `lib/services/widget_snapshot_builder.dart` | Builds the snapshot from plain inputs. All widget rules live here. |
| `lib/services/widget_snapshot_service.dart` | Collects inputs from the providers, debounces, skips unchanged snapshots, writes through `home_widget`. Also `HomeWidgetKinds` (App Group, storage key, widget kind / receiver names). |
| `lib/services/widget_launch_handler.dart` | Parses widget tap URIs and routes them. |
| `lib/util/habit_progress.dart` | Habit progress value and progress text, shared with the habit card so card and widgets always agree. |
| `lib/services/notification_action_handler.dart` | `openHabitDetails` — opens a habit's details page with the notification tap's cold start replay, `selectedDate` and stack reconciliation (widget rows); `openHabit` — the notification tap routine (Log progress over the main page, details as fallback), still used by the legacy `log` URI. |
| `ios/HabittWidgetsCore/.../WatchState.swift`, `android/habitt-core/.../watch/WatchState.kt` | `WatchOverlay.applyForWidgets` (the widgets' overlay) and `WatchOverlay.toggleAction` (what a check tap does), shared with the watch apps and unit tested. |
| `ios/HabittWidgetsCore/.../WidgetActionStore.swift` | iOS: the widgets' pending queue and outbox in the App Group (file coordinated), compiled into the extension and Runner. |
| `ios/HabittWidgets/ToggleHabitIntent.swift`, `android/app/.../widgets/WidgetActions.kt` | The check tap: `ToggleHabitIntent` (iOS 17+ `AppIntent`), `ToggleHabitAction` + `WidgetOutboxStore` (Android). |

## The snapshot (`v` 1)

Stored as a JSON string under the key `habitt_snapshot`.

```jsonc
{
  "v": 1,                          // bump when a field changes meaning; natives check it
  "generatedAt": "2026-11-24T08:30:00.000",
  "dayKey": "2026-11-24",          // the local day `today` describes
  "nextDayStartsAt": "2026-11-25T00:00:00.000",
  "hasHabits": true,               // false: no habits in the app at all (not just none today)
  "theme": { "light": { "accent": "#02D382" }, "dark": { "accent": "#11F29B" } },
  "strings": { "dayStreak", "daysStreak", "day", "days", "dayComplete", "dayCompleteBody", "nothingToday", "noHabits" },
                                   // dayStreak/daysStreak: the dayStreakLabel/daysStreakLabel ARB keys
                                   // ("day streak" / "days streak"), shared with the home page card
  "today":    DayBlock,
  "tomorrow": DayBlock             // today ended as it is now; used after nextDayStartsAt
}
```

`DayBlock`:

```jsonc
{
  "habits": [{
    "id": 5, "emoji": "🚿", "name": "Shower",   // name already in the app language
    "category": 2,                              // 1 Any time, 2 Morning, 3 Afternoon, 4 Evening
    "optional": false,
    "progress": 0.8,                            // habitProgressValue, 0–1
    "progressText": "8m / 10m",                 // as on the habit card
    "state": "partial",                         // done | partial | todo (picks the indicator)
    "canLog": true                              // has a tracking type
  }],
  "ring": [5, 7],                 // ids of counted (non-optional) habits, ring order
  "done": 1, "total": 2, "perfect": false,
  "streak": {
    "count": 12,                  // includes this day once it is perfect
    "health": "healthy",          // healthy | fading | critical | dormant
    "perfectToday": false,
    "line": "Keep it up!",        // one encouragement pick per day; dormant → start-a-streak invite
    "week": [{ "label": "W", "s": "perfect", "p": 1.0 }]  // 7 entries ending this day;
                                  // s: perfect | partial | miss | none | today, p: day progress
                                  // partial = a past day that isn't perfect but has progress (the
                                  // streak may still count it as a miss); miss = none at all (dot)
  },
  "upNext": {                     // what Up next shows while that part of day is current
    "morning":   { "label": "Morning", "icon": "morning", "habits": [1, 5, 9] },
    "afternoon": { ... },
    "evening":   { ... }          // null in all three when the day is perfect → Day complete
  }
}
```

### Rules the builder applies

- **Counted habits**: today's list is `HabitProvider.todaysHabits` (scheduled, not
  deleted, not paused, in app order). Optional habits are listed but are not
  in `ring`, `done`, `total` or `perfect`. `optional` is worked out for the
  block's own day (`Habit.isOptionalOn`), so a habit can be optional in
  `tomorrow` and not in `today`.
- **Streak**: `today.streak.count` = `StatsProvider.perfectDaysStreak` (which
  leaves today out) + 1 when today is perfect, exactly like the home streak
  card (`StatsProvider.shownPerfectDaysStreak`), so a first perfect day
  reads "1 day streak" in both; health via `resolveStreakHealth`. `tomorrow.streak` runs
  `computeCurrentStreak` over every day status up to and including today.
- **Up next section**: optional habits are left out (they never count
  towards the day, and Day complete takes over once the required ones are
  done). For the current part P it tries P, then Any time, then
  the later parts, then the earlier ones, and takes the first that still has
  something not done. At most three rows in app order; in a longer section,
  done habits make room first.
- **Parts of day** follow `categoryIdForMinutes`: Morning 04–12, Afternoon
  12–19, Evening 19–04. Natives pick the block for the current clock time.

### Fields for the watch apps

Each habit also carries `completed` and a `log` object, the strings block has
the list labels (`today`, `anyTime`, `morning`, `afternoon`, `evening`,
`optional`) and the watch UI text (`watch*`, plus the Wear OS wording
`wearHealthNote`, `wearLogOnPhone`, `wearUpdateNeededBody`), and the top
level has `watchAcks`. They are additive (`v` stays 1). Used by the Apple
Watch and Wear OS apps (`docs/watch_app.md`), and by Up next's checks
(`completed`, `log.kind`, `log.healthLinked`, the list labels to relabel a
section, `watchAcks` to drop confirmed taps).

## When the snapshot is written

`WidgetSnapshotService.start` (after the first frame in `main.dart`) listens
to `HabitProvider`, `StatsProvider`, `ColorProvider`, `LanguageProvider` and
`StateProvider`. Every notification marks it dirty; it writes 500 ms after
the last one, and only when the JSON (ignoring `generatedAt`) changed. That
covers taps in the app, the new-day reset, Health sync, cloud/local restore
merges and notification completions drained on open, since all of them notify
`HabitProvider`.

It also refreshes on resume (the day may have changed) and writes immediately
on pause, so the widgets are current when the app is backgrounded.

iOS throttles widget reloads asked for while the app is in the background (an
Apple Watch action can wake it, see `docs/watch_app.md`), and often drops
them. So a write made in the background is remembered, and on the next resume
(`WidgetSnapshotService.resumed`) the widgets are asked to redraw again, even
if the snapshot didn't change since.

Every write also goes to the watch apps (`WatchSyncService.pushSnapshot`
from `HomeWidgetSnapshotWriter`: the Apple Watch on iOS, the Wear OS Data
Layer on Android, see `docs/watch_app.md`).

**Known gap:** a notification "Complete" pressed while the app is not running
is queued (`PendingCompletionQueue`) and only applied, and shown in widgets,
the next time the app opens. (An Up next check shows in the widgets right
away, see below, and is likewise applied when the app opens.)

## Interactive Up next

On iOS 17+ and Android, the indicator of an Up next row toggles its habit
without opening the app: not done (`todo` / `partial`) → complete (100 % of
today's goal), done → un-complete (progress back to 0, a skipped habit is
un-skipped, as the habit card does). The rest of the row opens the habit's
details page. Health-linked and time-of-day habits are read-only, so a tap
can't override Health sync or log a made-up time: their whole row opens
details, and the indicator shows a chevron while not started (`icon_chevron`
/ `widget_chevron`, tinted like the empty check), the pie when partial and the
accent check when done. On iOS 15–16 (no interactive widgets) every row opens
details.

It reuses the watch apps' pipeline (`docs/watch_app.md`): a tap is an
ordinary `WatchAction` (`complete` / `uncomplete`, `v` 1, the row's day).

```
 tap ─▶ WatchOverlay.toggleAction (latest snapshot + outbox, decided at tap time;
        │                          nothing for a stale day or a read-only habit)
        ├─▶ pending queue  ─▶ WatchSyncService.drain ─▶ applyWatchAction ─▶ snapshot + watchAcks
        └─▶ widget outbox  ─▶ every widget draws WatchOverlay.applyForWidgets(block, outbox)
                              until the action's id is in watchAcks (or its day passed)
```

- **Two stores.** The *pending queue* is what the app drains and deletes;
  the *outbox* is what the widgets draw, pruned only by `watchAcks` and the
  shown day (`WatchOverlay.prune`). The drain removes the pending entry ~0.4 s
  before the new snapshot with the ack is written, so drawing from the queue
  would flicker back; the outbox doesn't. After midnight the widgets drop
  yesterday's taps from the outbox, while the queue keeps them until the app
  applies them to their own day.
- **Overlay.** `applyForWidgets` applies the newest outbox action per habit,
  recounts done/total/perfect (Today ring), recomputes Up next's sections
  with the builder's rules (Day complete once perfect), and when the day
  becomes perfect adds it to the streak (count + 1, perfect today, healthy,
  today's week marker perfect); otherwise it moves today's week marker to the
  day's progress. The streak's encouragement line waits for the app.
- **Stale taps.** A tap carries the day its row was drawn for; if that is no
  longer the shown day (the widget hadn't redrawn after midnight), nothing is
  queued and the widgets just redraw.
- **When it is applied.** App running (foreground, or still running in the
  background): right away, the snapshot (and acks) are rewritten. A suspended
  iOS app runs no code, so it drains on its next resume; an app that isn't
  running drains on its next launch. Until then every widget shows the change.

iOS:

- `ToggleHabitIntent` (`AppIntent`, `@available(iOS 17)`, `openAppWhenRun`
  false, `isDiscoverable` false so it isn't offered in Shortcuts / Siri,
  parameters `habitId` and `day`) runs in the extension: it appends to both
  stores of `WidgetActionStore`, posts the Darwin notification
  `com.shellz.habitt.widgetActionsAvailable` and reloads all timelines.
- `WidgetActionStore`: `widget_pending_actions.json` (max 500) and
  `widget_outbox.json` (max 100) in the App Group container, read and written
  under `NSFileCoordinator`, since the extension and Runner are separate
  processes. Self-contained (raw JSON), so Runner compiles it alone.
- `WatchBridge` (Runner): `peekActions` returns the watch queue plus the
  widget queue, `removeActions` removes from both, and it observes the Darwin
  notification to drain while the app is running.
- `HabittProvider` prunes the outbox and gives it to every entry; `entry.block`
  is the overlaid block.
- `AppIntents.framework` doesn't exist on iOS 15, so `HabittWidgets.xcconfig`
  weak-links it (`-weak_framework AppIntents`); check with
  `otool -l …/HabittWidgets.appex/HabittWidgets` (`LC_LOAD_WEAK_DYLIB`).

Android:

- `ToggleHabitAction` (Glance `ActionCallback`, parameters `habitId` and
  `day`) runs in the app's process: `WidgetOutboxStore.toggle` decides under
  one lock, calls `WearBridge.receive` (the durable queue, and
  `actionsAvailable` if a Flutter engine is attached), commits the outbox
  (private SharedPreferences `habitt_widget_outbox`, max 100), then all four
  widgets are updated (each on its own, one failing doesn't stop the rest).
- `HabittWidget` reads the outbox inside `provideContent` (a live Glance
  session recomposes on an update without calling `provideGlance` again) and
  draws `applyForWidgets`; it never writes while composing.
- R8: `proguard-rules.pro` keeps every `ActionCallback` in the widgets
  package with its no-argument constructor (Glance creates it by class name).

## Day boundary without the app

The snapshot carries `tomorrow` and `nextDayStartsAt`, so widgets switch days
on their own:

- **iOS**: the `TimelineProvider` returns entries for now, every 04:00,
  12:00 and 19:00 in the next 24 hours and `nextDayStartsAt` (from then on
  the `tomorrow` block), with reload policy `.atEnd`. WidgetKit renders them
  on its own schedule, so a boundary can show up a little late.
- **Android**: widgets choose today/tomorrow and the part of day from the
  clock whenever they render. `WidgetRefresh` keeps one inexact alarm
  (`AlarmManager.setWindow`, `RTC`, 10 minute window, so no exact-alarm
  permission and no wake-ups) armed for the next of 00:00, 04:00, 12:00,
  19:00 and `nextDayStartsAt`; `WidgetRefreshReceiver` redraws all four
  widgets and arms the next one. It also redraws on `TIME_SET`,
  `TIMEZONE_CHANGED`, `LOCALE_CHANGED`, `BOOT_COMPLETED` and
  `MY_PACKAGE_REPLACED` (alarms do not survive the last two). The alarm is
  re-armed whenever a widget renders and cancelled when none is placed. The
  plugin's `HomeWidget.scheduleWidgetUpdates` is not used: it would use exact
  alarms here, since the app holds `SCHEDULE_EXACT_ALARM` for habit alarms.

Opening the app rewrites the snapshot from real data, correcting anything the
`tomorrow` block could not know.

## Taps

Widgets launch `habitt://widget/home` or `habitt://widget/details?habit=<id>`
(iOS appends `homeWidget` to the query, which `home_widget` needs to recognise
the launch). `WidgetLaunchHandler.start` handles the launching tap and every
later one:

- `details` (Up next rows) → `NotificationActionHandler.openHabitDetails(id,
  day: today)`: that habit's details page, whatever its type or progress
  (selected date set to today, an open details page of the same habit kept,
  another one replaced, cold start replayed once habits are loaded).
- `home` (Streak, Streak week, Today ring, the rest of Up next) → back to the
  first route and the main tab.
- `log` → `NotificationActionHandler.openHabit(id, day: today)` (Log progress,
  details as fallback). No widget sends it anymore; it stays understood for
  widgets drawn before an update. A `details` or `log` URI without a valid
  habit id opens the home page.

When a tap is the first open of a new day, the streak celebration waits for
the tap to be handled (`NotificationActionHandler.tapOpening`, see
`docs/support_asks.md`) instead of covering it.

iOS registers the `habitt` URL scheme in `ios/Runner/Info.plist`. Android
needs the `es.antonborri.home_widget.action.LAUNCH` intent filter on
`MainActivity`.

Android, after the process died with the task still alive (memory pressure,
`kill`): the tap recreates `MainActivity` with the task's old intent and
delivers the tap through `onNewIntent` before Dart listens, so home_widget
would drop it. `MainActivity.onNewIntent` therefore keeps a widget launch as
the activity's intent (`initiallyLaunchedFromHomeWidget()` then reports it),
and `onCreate` neutralises a restored widget-launch intent so reopening the
app later does not replay an old tap.

`adb shell am force-stop` cancels all of the app's PendingIntents, widget
taps included: the first tap afterwards only wakes the app (Glance redraws
the widget with new intents), the second one opens it. Normal process death
does not do this.

## Native side

Names the Dart side uses (`HomeWidgetKinds`):

| | iOS widget `kind` | Android receiver |
|---|---|---|
| Streak | `HabittStreakWidget` | `com.shellz.habitt.widgets.StreakWidgetReceiver` |
| Streak week | `HabittStreakWeekWidget` | `com.shellz.habitt.widgets.StreakWeekWidgetReceiver` |
| Today ring | `HabittTodayRingWidget` | `com.shellz.habitt.widgets.TodayRingWidgetReceiver` |
| Up next | `HabittUpNextWidget` | `com.shellz.habitt.widgets.UpNextWidgetReceiver` |

App Group: `group.com.shellz.habitt`. Widget picker names and descriptions
are the `widget*Name` / `widget*Description` ARB keys.

### Android (Jetpack Glance)

Code in `android/app/src/main/kotlin/com/shellz/habitt/widgets/`:

| File | Role |
|---|---|
| `WidgetSnapshot.kt` | Parses the snapshot (`v` must be 1), `placeholder` for before the first one, `blockAt(now)` (tomorrow from `nextDayStartsAt` on), `PartOfDay` (04/12/19), `WidgetClock.nextUpdate`. Pure Kotlin + org.json in the `:habitt-core` module (`android/habitt-core`, shared with the Wear OS app, which also reads the watch fields), tested in `android/habitt-core/src/test/.../WidgetSnapshotTest.kt` (`./gradlew :habitt-core:test`). |
| `HabittWidgets.kt` | The four `GlanceAppWidget`s and receivers (`HomeWidgetGlanceWidgetReceiver`, state from home_widget's preferences, `SizeMode.Exact`). |
| `WidgetUi.kt` | Colours (light/dark pairs from the design canvas, accent from the snapshot), tap links, bitmaps for what RemoteViews cannot draw (ring segments, week arcs, pies), shared pieces. |
| `WidgetActions.kt` | Up next's check: `ToggleHabitAction` and `WidgetOutboxStore` (see [Interactive Up next](#interactive-up-next)). |
| `WidgetRefresh.kt` | The boundary alarm and its receiver (see above). |

How it is drawn:

- **Light/dark without a redraw**: backgrounds are drawables with `-night`
  variants (`widget_bg_streak_*`, `widget_bg_tile_*`, `widget_bg_week_*`,
  `widget_bg_plain`, `widget_bg_upnext`: gradient, radial glow and artwork in
  one `layer-list`), and every other shape is a white mask (vector or bitmap)
  tinted with a day/night `ColorProvider`. On Android 12+ the launcher switches
  both itself; older versions pick the mode at the next redraw.
- Corner radius 24 (Up next rows 20, its streak tile 18); `cornerRadius` clips
  only on Android 12+, so on 8–11 the glow can show at the corners.
- Text uses the system font (widgets cannot use Satoshi).
- Today ring: track, fill (both tinted masks) and an emoji layer drawn with
  `Canvas` at the widget's size; `done/total` or an accent check in the
  centre. Above 8 habits the segments give way to one plain ring filled to the
  day's progress (done habits count 1, partial ones their share), no emojis. Tap: the home page.
- Up next: as many rows as fit the height (at most 3), the section's label and
  icon (sun, moon, clock for Any time); "Day complete" when the section is null
  and the day has habits, `nothingToday` when it has none. Android cells are
  taller than the iOS design (a 4×2 is about 360×220 dp against 364×170), so
  Up next keeps the iOS text sizes and lets its three rows grow to fill the
  height (40 to 56 dp, 6 dp apart, bigger emoji discs). On an iOS-sized cell it
  is the iOS design. (Scaled and centred variants were compared and dropped;
  see `reports/android_widgets_report.md`.)
- No habits in the app at all (`hasHabits` false): Today ring and Up next show
  the app's empty box art (`widget_art_empty_box`) over `noHabits`. Rows open the
  habit's details (the check toggles it), the rest of the widget the home page.
- Streak / Streak week open the home page. Dormant streak: 0, "days streak"
  and the invite line, drawn with the healthy look (as the home page streak
  card does).
- Before the app wrote its first snapshot (installed, not opened yet) the
  widgets draw `WidgetStore.placeholder`: no habits, a 0 streak and an empty
  week, from the native strings in the device language.
- Picker previews: `drawable-nodpi/widget_preview_*.png`, cropped from emulator
  screenshots of the real widgets (light, Habitt green). Recapture them when a
  widget's look changes.
- **R8 must keep the widget classes apart** (and keep `ToggleHabitAction`, see
  [Interactive Up next](#interactive-up-next)): Glance maps each receiver to its
  `GlanceAppWidget` by class name, and `updateAll()` finds a widget's IDs
  through that map. R8 used to merge the four `HabittWidget` subclasses into
  one class (horizontal class merging), so the boundary refresh drew the
  Streak widget into every widget until the next per-widget update.
  `android/app/proguard-rules.pro` keeps every `GlanceAppWidget` subclass in
  the package; a new widget there is covered automatically. Check: in
  `build/app/outputs/mapping/release/mapping.txt` each widget has its own
  `com.shellz.habitt.widgets.<Name>Widget -> …` line.
- `MainActivity` has the `es.antonborri.home_widget.action.LAUNCH` intent
  filter; taps use home_widget's `actionStartActivity<MainActivity>(context, uri)`.

Generated resources (rerun after changing the source):

- `dart run tool/svg_to_vector_drawable.dart`: `widget_art_*` VectorDrawables
  from `assets/images/new-svg/streak.svg`, `streak-fade.svg`, `ice-left.svg`,
  `ice-over.svg`, `empty-box.svg` (drop shadow dropped), and the Wear OS
  app's `wear_art_streak`.
- `dart run tool/gen_android_widget_strings.dart`: `values[-xx]/widget_strings.xml`
  from the `widget*Name` / `widget*Description` ARB keys, plus the strings
  the placeholder needs (`youHaventAddedAnyHabitsYet`, `dayStreakLabel`,
  `daysStreakLabel`, `day`, `days`, `widgetStartStreak`). The same tool
  writes the Wear OS app's `wear_strings.xml` (`docs/watch_app.md`).

### iOS (SwiftUI + WidgetKit)

A Widget Extension target `HabittWidgets` (bundle id
`com.shellz.habitt.HabittWidgets`, iOS 15.6+) embedded in Runner through an
"Embed Foundation Extensions" phase placed before Flutter's "Thin Binary"
script (after it Xcode reports a dependency cycle). Both targets carry the
App Group `group.com.shellz.habitt` (`Runner/Runner.entitlements`,
`HabittWidgets/HabittWidgets.entitlements`). The extension is not in the
Podfile and links no Flutter, pod or Swift package: its base configuration
`HabittWidgets.xcconfig` includes only `Flutter/Generated.xcconfig`, for
`FLUTTER_BUILD_NAME` / `FLUTTER_BUILD_NUMBER`, so its version always matches
the app's.

Code in `ios/HabittWidgets/` plus one shared model:

| File | Role |
|---|---|
| `ios/HabittWidgetsCore/Sources/HabittWidgetsCore/WidgetSnapshot.swift` | Snapshot model and `Codable` decoding (`v` must be 1, ids `Int64`, older snapshots fall back as on Android), `block(at:)` (tomorrow from `nextDayStartsAt` on), `PartOfDay` (04/12/19), `WidgetTimeline.entryDates`, `WidgetLinks` (tap URLs), the placeholder and the gallery sample. Foundation only; compiled into the extension as a source file and tested on the Mac with `cd ios/HabittWidgetsCore && swift test` (`Tests/.../WidgetSnapshotTests.swift`). `WatchState.swift` (overlay) and `WidgetActionStore.swift` are compiled in too (`WidgetOverlayTests.swift`). |
| `ToggleHabitIntent.swift` | Up next's check on iOS 17+ (see [Interactive Up next](#interactive-up-next)). |
| `HabittWidgetsBundle.swift` | The `WidgetBundle` of the four widgets. |
| `WidgetProvider.swift` | `HabittProvider` (one `TimelineProvider` for all kinds), `WidgetStore` (reads `UserDefaults(suiteName:)`, builds the placeholder from the extension's strings), logs each timeline under the `com.shellz.habitt.widgets` subsystem. |
| `WidgetStyle.swift` | Colours (light, dark and tinted, from the design canvas; accent from the snapshot), `Ember` (mood gradient and glows), Satoshi fonts, `widgetBackground` (`containerBackground` on iOS 17+), `accentable`, `TintReader` (iOS 16+ `widgetRenderingMode`). |
| `WidgetPieces.swift` | Ember art (glow, flame, ice), badge, accent check, pie, ring arc, no-habits state, card border. |
| `StreakWidget.swift`, `StreakWeekWidget.swift`, `TodayRingWidget.swift`, `UpNextWidget.swift` | The four widgets. |

How it is drawn:

- Every configuration uses `contentMarginsDisabled()` and draws edge to
  edge; sizes are the design's 170 / 364×170 points times the widget's scale
  (`u`), so smaller and larger phones keep the proportions. The system clips
  to its own corner radius.
- Light/dark follows the system (`colorScheme`). On a tinted or clear home
  screen (iOS 18+ accented rendering) the colours switch to the design's
  "iOS tinted" values, glows are dropped, artwork is desaturated and the ring
  fill, checks and pies take the tint (`widgetAccentable`).
- The ember glow and artwork are an overlay: they are bigger than the card
  and must not take part in layout (the tile's glow once widened Up next's
  104 pt tile over its padding).
- Text is Satoshi (Regular, Medium, Bold), bundled from `assets/new-fonts` via
  `UIAppFonts`. It follows Dynamic Type up to `.xxLarge`; longer text scales
  down (`minimumScaleFactor`) rather than overflowing.
- Today ring: `RingArc` segments (stroke 26, butt caps, 4° gaps), emojis
  centred on their segments; above 8 habits one plain ring to the day's
  progress. Up next: header, up to three rows (a `Link` to details, the check
  a `Button(intent:)` on iOS 17+), "Day complete", `nothingToday` or the
  empty box, and the streak tile. Taps everywhere else use `widgetURL`.
- Before the first snapshot the widgets draw `WidgetSnapshot.placeholder`:
  no habits, a 0 streak, weekday letters for the last 7 days, in the
  language the extension's strings resolved to.
- Widget gallery (`context.isPreview`): the user's real data once they have
  habits; before that `WidgetSnapshot.sample` (a 12 day streak, five premade
  habits at different stages) instead of the empty box. There are no
  separate preview images.
- Taps: `habitt://widget/home?homeWidget` and
  `habitt://widget/details?habit=<id>&homeWidget`. `AppDelegate` needs nothing:
  home_widget 0.10 registers as an application and scene delegate and picks
  the URL up on cold start (`scene(_:willConnectTo:)`) and warm start.

Generated resources (rerun after changing the source):

- `dart run tool/gen_ios_widget_strings.dart`: `<lang>.lproj/Localizable.strings`
  (keyed by ARB key) from the `widget*Name` / `widget*Description` ARB keys and
  the placeholder and gallery sample strings (`premadeHabit*`, `morning` /
  `afternoon` / `evening`, `streakPraiseExtra2`), for every
  `lib/l10n/app_<lang>.arb`.
- `dart run tool/gen_ios_widget_art.dart`: `Assets.xcassets` image sets,
  `art_*` from the five app SVGs (filters and clip paths dropped, which the
  asset catalog cannot render) and the template `icon_*` (sun, moon, clock,
  check, chevron). A new language also needs its region in the project's
  `knownRegions` and a reference in the `Localizable.strings` variant group.

Building for the simulator with Xcode 27: `lipo -verify_arch` rejects two
architectures, so `flutter build ios --simulator` fails in Flutter's own
`debug_unpack_ios` step. Build one architecture instead:
`FLUTTER_XCODE_ARCHS=arm64 flutter build ios --simulator` (or `flutter run`).

## Adding or changing a widget

1. Add what it needs to the snapshot in `WidgetSnapshotBuilder` (bump `v` if
   an existing field changes meaning) and cover it in
   `test/services/widget_snapshot_builder_test.dart`.
2. Add its kind / receiver to `HomeWidgetKinds`.
3. Build the native views from the snapshot only.
4. Update this file.
