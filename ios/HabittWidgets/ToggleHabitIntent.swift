import AppIntents
import Foundation
import WidgetKit

// Up next's interactive check (iOS 17+, docs/home_widgets.md): completes or
// un-completes a habit without opening the app. The action is queued for the
// app (WidgetActionStore → WatchBridge → WatchSyncService, the watch apps'
// pipeline) and drawn by every widget at once through the outbox overlay.
// AppIntents is weak-linked (HabittWidgets.xcconfig): it doesn't exist on
// iOS 15, where Up next rows only open the habit's details.

@available(iOS 17.0, *)
struct ToggleHabitIntent: AppIntent {
  static var title: LocalizedStringResource = "Toggle habit"
  /// Only the widget runs it: not offered in Shortcuts, Siri or Spotlight.
  static var isDiscoverable: Bool = false
  static var openAppWhenRun: Bool = false

  @Parameter(title: "Habit")
  var habitId: Int

  /// The `yyyy-MM-dd` day the row was drawn for.
  @Parameter(title: "Day")
  var day: String

  init() {}

  init(habitId: Int64, day: String) {
    self.habitId = Int(habitId)
    self.day = day
  }

  func perform() async throws -> some IntentResult {
    WidgetToggle.toggle(habitId: Int64(habitId), day: day)
    return .result()
  }
}

enum WidgetToggle {
  /// Queues the toggle of `habitId` (decided on what the widgets show right
  /// now), then redraws every widget. A row drawn for a day no longer shown
  /// only redraws.
  static func toggle(habitId: Int64, day: String, now: Date = Date()) {
    defer { WidgetCenter.shared.reloadAllTimelines() }
    guard let snapshot = WidgetStore.load(), let store = WidgetActionStore.shared() else { return }
    let calendar = Calendar.current
    let outbox = store.outbox().compactMap(WatchAction.init(json:))
    guard
      let action = WatchOverlay.toggleAction(
        snapshot: snapshot, outbox: outbox, habitId: habitId, day: day, now: now, calendar: calendar)
    else {
      WidgetStore.log.notice("toggle \(habitId, privacy: .public) ignored (day \(day, privacy: .public))")
      return
    }
    store.append(action.json)
    WidgetStore.pruneOutbox(store, snapshot: snapshot, now: now, calendar: calendar)
    WidgetActionStore.postActionsAvailable()
    WidgetStore.log.notice(
      "toggle \(habitId, privacy: .public) \(action.type.rawValue, privacy: .public) day=\(action.day, privacy: .public)")
  }
}
