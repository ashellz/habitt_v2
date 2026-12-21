import Foundation

// The Up next widget's actions on iOS (docs/home_widgets.md). The widget
// extension (HabittWidgets) and the app (Runner, WatchBridge) are separate
// processes that share only the App Group container, so both stores are JSON
// files there, read and written under NSFileCoordinator so an append from the
// widget can never race a removal by the app.
//
// - pending: the durable queue the app drains (WatchBridge `peekActions` /
//   `removeActions`, then WatchSyncService). Kept until applied, across
//   reboots and midnight.
// - outbox: what the widgets draw on top of the snapshot until it lists the
//   action in `watchAcks` (WatchOverlay.prune), so they never flicker back.
//
// Self-contained (raw JSON action objects, Foundation only): Runner compiles
// this file alone, without the snapshot model.
public final class WidgetActionStore {
  public static let appGroup = "group.com.shellz.habitt"
  public static let pendingFileName = "widget_pending_actions.json"
  public static let outboxFileName = "widget_outbox.json"
  /// Darwin notification the widget posts after queueing, so a running app
  /// drains right away.
  public static let actionsAvailableNotification = "com.shellz.habitt.widgetActionsAvailable"
  /// Older entries are dropped beyond these (as the watch queue and outbox).
  public static let maxPending = 500
  public static let maxOutbox = 100

  public let directory: URL

  public init(directory: URL) {
    self.directory = directory
  }

  /// The store in the App Group container; nil when the group isn't available.
  public static func shared() -> WidgetActionStore? {
    guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
      return nil
    }
    return WidgetActionStore(directory: url)
  }

  private var pendingURL: URL { directory.appendingPathComponent(Self.pendingFileName) }
  private var outboxURL: URL { directory.appendingPathComponent(Self.outboxFileName) }

  // MARK: Widget side

  /// Queues `action` (an action object with an `id`): first durably for the
  /// app, then in the outbox for the widgets. Duplicate ids are ignored.
  public func append(_ action: [String: Any]) {
    guard let id = action["id"] as? String, !id.isEmpty, JSONSerialization.isValidJSONObject(action) else {
      return
    }
    mutate(pendingURL) { list in
      guard !list.contains(where: { ($0["id"] as? String) == id }) else { return list }
      return Array((list + [action]).suffix(Self.maxPending))
    }
    mutate(outboxURL) { list in
      guard !list.contains(where: { ($0["id"] as? String) == id }) else { return list }
      return Array((list + [action]).suffix(Self.maxOutbox))
    }
  }

  /// The outbox, oldest first.
  public func outbox() -> [[String: Any]] { read(outboxURL) }

  /// Keeps only the outbox entries `keep` accepts (pruning acked and stale
  /// actions).
  public func pruneOutbox(keep: @escaping ([String: Any]) -> Bool) {
    mutate(outboxURL) { $0.filter(keep) }
  }

  /// Tells a running app that actions are waiting.
  public static func postActionsAvailable() {
    CFNotificationCenterPostNotification(
      CFNotificationCenterGetDarwinNotifyCenter(),
      CFNotificationName(actionsAvailableNotification as CFString), nil, nil, true)
  }

  // MARK: App side

  /// The pending queue, oldest first.
  public func pending() -> [[String: Any]] { read(pendingURL) }

  /// Removes the applied (or dropped) ids from the pending queue.
  public func removePending(ids: Set<String>) {
    guard !ids.isEmpty else { return }
    mutate(pendingURL) { list in list.filter { !ids.contains(($0["id"] as? String) ?? "") } }
  }

  // MARK: Files

  private func read(_ url: URL) -> [[String: Any]] {
    var result: [[String: Any]] = []
    var error: NSError?
    NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &error) { url in
      result = Self.decode(try? Data(contentsOf: url))
    }
    return result
  }

  /// Read-modify-write under one coordinated write, so concurrent callers
  /// (in this process or the other one) take turns.
  private func mutate(_ url: URL, _ transform: ([[String: Any]]) -> [[String: Any]]) {
    var error: NSError?
    NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forMerging, error: &error) { url in
      let current = Self.decode(try? Data(contentsOf: url))
      let next = transform(current)
      if next.isEmpty {
        if FileManager.default.fileExists(atPath: url.path) { try? FileManager.default.removeItem(at: url) }
        return
      }
      guard let data = try? JSONSerialization.data(withJSONObject: next) else { return }
      try? data.write(to: url, options: .atomic)
    }
    if let error { NSLog("[WIDGETS] action store write failed: \(error)") }
  }

  private static func decode(_ data: Data?) -> [[String: Any]] {
    guard let data, let list = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return [] }
    return list.compactMap { $0 as? [String: Any] }
  }
}
