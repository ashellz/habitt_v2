import Foundation

// The Apple Watch side of the watch ↔ phone contract (docs/watch_app.md).
// Foundation only, so it is unit tested on the Mac with `swift test` and
// compiled as is into the HabittWatch app.

/// What the watch asks the phone to do. Values are absolute ("set 8"), never
/// increments, so a resend or a duplicate is harmless.
public struct WatchAction: Codable, Equatable, Identifiable {
  /// Bumped only for a breaking change to this message.
  public static let version = 1

  public enum Kind: String, Codable { case complete, uncomplete, setAmount, setDuration }

  public var v: Int
  public var id: String
  public var type: Kind
  public var habitId: Int64
  /// The `yyyy-MM-dd` key of the day block the user acted on.
  public var day: String
  /// setAmount: the count. setDuration: seconds. Absent otherwise.
  public var value: Int?
  /// Watch local time, `yyyy-MM-ddTHH:mm:ss.SSS`, for ordering on the phone.
  public var at: String

  public init(
    id: String = UUID().uuidString, type: Kind, habitId: Int64, day: String, value: Int? = nil,
    at: Date = Date(), calendar: Calendar = .current
  ) {
    self.v = Self.version
    self.id = id
    self.type = type
    self.habitId = habitId
    self.day = day
    self.value = value
    self.at = WatchDates.localTimestamp(at, calendar: calendar)
  }

  /// The message dictionary sent over WatchConnectivity.
  public var message: [String: Any] {
    var m: [String: Any] = [
      "v": v, "id": id, "type": type.rawValue, "habitId": habitId, "day": day, "at": at,
    ]
    if let value { m["value"] = value }
    return ["watchAction": m]
  }
}

extension WatchAction {
  /// An action from its JSON object (the widget stores keep raw objects);
  /// nil when unreadable.
  public init?(json: [String: Any]) {
    guard JSONSerialization.isValidJSONObject(json),
      let data = try? JSONSerialization.data(withJSONObject: json),
      let action = try? JSONDecoder().decode(WatchAction.self, from: data)
    else { return nil }
    self = action
  }

  /// The action object itself (`message` without the `watchAction` wrapper).
  public var json: [String: Any] {
    (message["watchAction"] as? [String: Any]) ?? [:]
  }
}

public enum WatchDates {
  /// `yyyy-MM-dd` of `date` in `calendar`'s time zone.
  public static func dayKey(_ date: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  /// Like Dart's `DateTime.toIso8601String()` of a local time.
  public static func localTimestamp(_ date: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: date)
    return String(
      format: "%04d-%02d-%02dT%02d:%02d:%02d.%03d", c.year ?? 0, c.month ?? 0, c.day ?? 0,
      c.hour ?? 0, c.minute ?? 0, c.second ?? 0, (c.nanosecond ?? 0) / 1_000_000)
  }
}

extension WidgetSnapshot {
  /// The key of the day the watch shows at `now`: `dayKey`, or tomorrow's
  /// once `nextDayStartsAt` has passed.
  public func shownDayKey(at now: Date, calendar: Calendar) -> String {
    now >= nextDayStartsAt ? WatchDates.dayKey(nextDayStartsAt, calendar: calendar) : dayKey
  }
}

/// The watch's own changes on top of the phone's snapshot, until the phone
/// confirms them.
public enum WatchOverlay {
  /// How many unconfirmed actions the watch keeps at most.
  public static let maxOutbox = 100

  /// Drops actions the phone acknowledged and actions for a day the watch
  /// no longer shows.
  public static func prune(_ outbox: [WatchAction], snapshot: WidgetSnapshot, shownDay: String) -> [WatchAction] {
    let acked = Set(snapshot.watchAcks)
    let kept = outbox.filter { !acked.contains($0.id) && $0.day == shownDay }
    return Array(kept.suffix(maxOutbox))
  }

  /// `block` with the latest outbox action of each habit applied, and the
  /// day's done/total/perfect recounted.
  public static func apply(_ block: DayBlock, day: String, outbox: [WatchAction]) -> DayBlock {
    var latest: [Int64: WatchAction] = [:]
    for a in outbox where a.day == day { latest[a.habitId] = a }
    guard !latest.isEmpty else { return block }

    var out = block
    out.habits = block.habits.map { h in
      guard let a = latest[h.id] else { return h }
      return applying(a, to: h)
    }
    let counted = out.ringHabits
    out.done = counted.filter(\.isDone).count
    out.total = counted.count
    out.perfect = !counted.isEmpty && out.done == counted.count
    return out
  }

  /// What a tap on an Up next row's indicator does, decided when it runs
  /// (the widget may not have redrawn since an earlier tap): complete a
  /// habit not done, un-complete a done one. Nil, so nothing is queued, when
  /// the row was drawn for a day that is no longer shown (the widget hadn't
  /// redrawn after midnight), or the habit is missing or read-only.
  public static func toggleAction(
    snapshot: WidgetSnapshot, outbox: [WatchAction], habitId: Int64, day: String, now: Date,
    calendar: Calendar
  ) -> WatchAction? {
    let shownDay = snapshot.shownDayKey(at: now, calendar: calendar)
    guard day == shownDay else { return nil }
    let pending = prune(outbox, snapshot: snapshot, shownDay: shownDay)
    let block = apply(snapshot.block(at: now), day: shownDay, outbox: pending)
    guard let habit = block.habit(habitId), !habit.watchReadOnly else { return nil }
    return WatchAction(
      type: habit.isDone ? .uncomplete : .complete, habitId: habitId, day: shownDay, at: now,
      calendar: calendar)
  }

  /// `apply`, plus what the home screen widgets draw from the day block:
  /// Up next's sections (as `WidgetSnapshotBuilder._upNext`), and the streak
  /// and today's week marker once the overlay makes the day perfect. The
  /// streak's encouragement line stays as it is until the app rewrites the
  /// snapshot.
  public static func applyForWidgets(
    _ block: DayBlock, day: String, strings: WidgetSnapshot.Strings, outbox: [WatchAction]
  ) -> DayBlock {
    guard outbox.contains(where: { $0.day == day }) else { return block }
    var out = apply(block, day: day, outbox: outbox)
    out.upNext = upNextSections(out, previous: block.upNext, strings: strings)

    var streak = out.streak
    if out.perfect, !block.streak.perfectToday {
      streak.count += 1
      streak.perfectToday = true
      streak.health = .healthy
      if !streak.week.isEmpty {
        streak.week[streak.week.count - 1].status = .perfect
        streak.week[streak.week.count - 1].progress = 1
      }
    } else if !out.perfect, let last = streak.week.last,
      last.status == .today || last.status == .partial
    {
      streak.week[streak.week.count - 1].progress = out.dayProgress
    }
    out.streak = streak
    return out
  }

  /// Up next's three sections for `block`, null in all of them once the day
  /// is perfect (Day complete).
  static func upNextSections(
    _ block: DayBlock, previous: [PartOfDay: UpNextSection], strings: WidgetSnapshot.Strings
  ) -> [PartOfDay: UpNextSection] {
    if block.perfect { return [:] }
    var result: [PartOfDay: UpNextSection] = [:]
    for part in PartOfDay.allCases {
      if let section = upNextSection(block, part: part, previous: previous, strings: strings) {
        result[part] = section
      }
    }
    return result
  }

  /// Category ids as in the app: 1 Any time, 2 Morning, 3 Afternoon, 4 Evening.
  private static let anyTimeCategory = 1
  private static let maxUpNextRows = 3

  private static func categoryOf(_ part: PartOfDay) -> Int {
    switch part {
    case .morning: return 2
    case .afternoon: return 3
    case .evening: return 4
    }
  }

  private static func upNextSection(
    _ block: DayBlock, part: PartOfDay, previous: [PartOfDay: UpNextSection],
    strings: WidgetSnapshot.Strings
  ) -> UpNextSection? {
    let current = categoryOf(part)
    let parts = [2, 3, 4]
    let order = [current, anyTimeCategory] + parts.filter { $0 > current } + parts.filter { $0 < current }
    for category in order {
      // optional habits never count towards the day, so Up next skips them
      var section = block.habits.filter { $0.category == category && !$0.optional }
      guard section.contains(where: { !$0.isDone }) else { continue }
      while section.count > maxUpNextRows {
        if let firstDone = section.firstIndex(where: \.isDone) {
          section.remove(at: firstDone)
        } else {
          section.removeLast()
        }
      }
      let key = sectionKey(category)
      return UpNextSection(
        label: sectionLabel(key, part: part, previous: previous, strings: strings), icon: key,
        habitIds: section.map(\.id))
    }
    return nil
  }

  /// The snapshot's `icon` for a category ("anyTime", "morning", ...), also
  /// the key of its label in `strings`.
  private static func sectionKey(_ category: Int) -> String {
    switch category {
    case 2: return "morning"
    case 3: return "afternoon"
    case 4: return "evening"
    default: return "anyTime"
    }
  }

  /// The label in the app's language; an older snapshot without the labels
  /// keeps the one the app wrote for that section.
  private static func sectionLabel(
    _ key: String, part: PartOfDay, previous: [PartOfDay: UpNextSection], strings: WidgetSnapshot.Strings
  ) -> String {
    if let label = strings.labels[key], !label.isEmpty { return label }
    if let own = previous[part], own.icon == key, !own.label.isEmpty { return own.label }
    let others = PartOfDay.allCases.compactMap { previous[$0] }
    if let label = others.first(where: { $0.icon == key })?.label, !label.isEmpty { return label }
    return key
  }

  /// What `action` does to `habit`, mirroring the app: completing sets the
  /// value to the target, un-completing resets it to 0, a value at or over
  /// the target completes.
  public static func applying(_ action: WatchAction, to habit: WidgetHabit) -> WidgetHabit {
    var h = habit
    let target = h.log.target
    switch action.type {
    case .complete:
      h.completed = true
      if h.log.kind != nil { h.log.value = target }
    case .uncomplete:
      h.completed = false
      h.log.value = 0
    case .setAmount, .setDuration:
      let value = max(action.value ?? 0, 0)
      h.log.value = value
      h.completed = target > 0 && value >= target
    }
    if h.completed {
      h.state = .done
      h.progress = 1
    } else {
      h.progress = target > 0 ? min(Double(h.log.value) / Double(target), 1) : 0
      h.state = h.progress > 0 ? .partial : .todo
    }
    h.progressText = progressText(h)
    return h
  }

  /// The habit card's progress line for the overlaid value ("3 / 10 pages",
  /// "6m / 10m"); the snapshot's own text is stale once the value changed.
  public static func progressText(_ h: WidgetHabit) -> String {
    let log = h.log
    switch log.kind {
    case .amount:
      let unit = log.unit.isEmpty ? "" : " \(log.unit)"
      if h.completed { return "\(log.value)\(unit)" }
      if log.value > 0 { return "\(log.value) / \(log.target)\(unit)" }
      return "\(log.target)\(unit)"
    case .duration:
      if h.completed || log.value >= log.target { return durationString(log.value) }
      if log.value > 0 { return "\(durationString(log.value)) / \(durationString(log.target))" }
      return durationString(log.target)
    default:
      return h.progressText
    }
  }

  /// Same as the app's `getDurationString`: "1h5m", "10m", "30s", "0m".
  public static func durationString(_ seconds: Int) -> String {
    let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
    var parts: [String] = []
    if h > 0 { parts.append("\(h)h") }
    if m > 0 { parts.append("\(m)m") }
    if s > 0 { parts.append("\(s)s") }
    return parts.isEmpty ? "0m" : parts.joined()
  }
}
