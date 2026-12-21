import XCTest

@testable import HabittWidgetsCore

/// The home screen widgets' overlay (`WatchOverlay.applyForWidgets`) and the
/// App Group action store (`WidgetActionStore`).
final class WidgetOverlayTests: XCTestCase {
  private var calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
  }()

  private let day = "2026-12-20"
  private let strings = WidgetSnapshot.Strings(
    dayStreak: "day streak", daysStreak: "days streak", day: "day", days: "days", dayComplete: "Day complete",
    dayCompleteBody: "", nothingToday: "", noHabits: "",
    labels: ["anyTime": "Any time", "morning": "Morning", "afternoon": "Afternoon", "evening": "Evening"])

  private func habit(
    _ id: Int64, category: Int = 2, kind: HabitLog.Kind? = nil, target: Int = 0, value: Int = 0,
    state: WidgetHabit.State = .todo, optional: Bool = false
  ) -> WidgetHabit {
    WidgetHabit(
      id: id, emoji: "📖", name: "H\(id)", category: category, optional: optional,
      progress: state == .done ? 1 : (target > 0 ? Double(value) / Double(target) : 0),
      state: state, log: HabitLog(kind: kind, target: target, value: value))
  }

  private func block(
    _ habits: [WidgetHabit], perfectToday: Bool = false, count: Int = 4, health: StreakInfo.Health = .fading
  ) -> DayBlock {
    let counted = habits.filter { !$0.optional }
    var b = DayBlock(
      habits: habits, ring: counted.map(\.id), done: counted.filter(\.isDone).count, total: counted.count,
      perfect: false,
      streak: StreakInfo(
        count: count, health: health, perfectToday: perfectToday, line: "Keep going",
        week: [
          WeekDay(label: "M", status: .perfect, progress: 1),
          WeekDay(label: "S", status: .today, progress: 0),
        ]),
      upNext: [:])
    b.perfect = !counted.isEmpty && b.done == counted.count
    b.upNext = WatchOverlay.upNextSections(b, previous: [:], strings: strings)
    return b
  }

  private func action(_ type: WatchAction.Kind, _ id: Int64, day: String? = nil) -> WatchAction {
    WatchAction(type: type, habitId: id, day: day ?? self.day, calendar: calendar)
  }

  func testNoActionsKeepsTheBlock() {
    let b = block([habit(1), habit(2)])
    XCTAssertEqual(WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: []), b)
    XCTAssertEqual(
      WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 1, day: "2026-12-19")]),
      b)
  }

  func testCompleteUpdatesRingAndRows() {
    let b = block([habit(1), habit(2)])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 1)])
    XCTAssertEqual(out.done, 1)
    XCTAssertEqual(out.total, 2)
    XCTAssertFalse(out.perfect)
    XCTAssertEqual(out.upNext[.morning]?.habitIds, [1, 2])
    XCTAssertEqual(out.habit(1)?.state, .done)
    XCTAssertEqual(out.streak.week.last?.progress ?? -1, 0.5, accuracy: 0.0001)
    XCTAssertEqual(out.streak.count, 4)
  }

  func testPartialAmountCompletesToTarget() {
    let b = block([habit(1, kind: .amount, target: 10, value: 4, state: .partial), habit(2)])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 1)])
    XCTAssertEqual(out.habit(1)?.state, .done)
    XCTAssertEqual(out.habit(1)?.log.value, 10)
  }

  func testUncompleteResetsToTodo() {
    let b = block([habit(1, kind: .duration, target: 600, value: 600, state: .done), habit(2)])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.uncomplete, 1)])
    XCTAssertEqual(out.habit(1)?.state, .todo)
    XCTAssertEqual(out.habit(1)?.log.value, 0)
    XCTAssertEqual(out.done, 0)
  }

  func testRapidToggleUsesTheLatest() {
    let b = block([habit(1), habit(2)])
    let out = WatchOverlay.applyForWidgets(
      b, day: day, strings: strings, outbox: [action(.complete, 1), action(.uncomplete, 1)])
    XCTAssertEqual(out.habit(1)?.state, .todo)
    XCTAssertEqual(out.done, 0)
  }

  func testSectionRollsOverToAnyTimeThenLaterParts() {
    // morning: 1; any time: 2; evening: 3
    let b = block([habit(1, category: 2), habit(2, category: 1), habit(3, category: 4)])
    XCTAssertEqual(b.upNext[.morning]?.label, "Morning")
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 1)])
    XCTAssertEqual(out.upNext[.morning]?.label, "Any time")
    XCTAssertEqual(out.upNext[.morning]?.icon, "anyTime")
    XCTAssertEqual(out.upNext[.morning]?.habitIds, [2])
    let more = WatchOverlay.applyForWidgets(
      b, day: day, strings: strings, outbox: [action(.complete, 1), action(.complete, 2)])
    XCTAssertEqual(more.upNext[.morning]?.label, "Evening")
    XCTAssertEqual(more.upNext[.morning]?.habitIds, [3])
  }

  func testLongSectionDropsDoneRowsFirst() {
    let b = block([habit(1), habit(2), habit(3), habit(4), habit(5)])
    XCTAssertEqual(b.upNext[.morning]?.habitIds, [1, 2, 3])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 2)])
    XCTAssertEqual(out.upNext[.morning]?.habitIds, [1, 3, 4])
  }

  func testOptionalHabitsAreNotInUpNext() {
    let b = block([habit(1), habit(2, optional: true)])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.uncomplete, 1)])
    XCTAssertEqual(out.upNext[.morning]?.habitIds, [1])
  }

  func testPerfectDayShowsDayCompleteAndBumpsTheStreak() {
    let b = block([habit(1, state: .done), habit(2), habit(3, optional: true)])
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 2)])
    XCTAssertTrue(out.perfect)
    XCTAssertTrue(out.upNext.isEmpty)
    XCTAssertEqual(out.streak.count, 5)
    XCTAssertTrue(out.streak.perfectToday)
    XCTAssertEqual(out.streak.health, .healthy)
    XCTAssertEqual(out.streak.week.last?.status, .perfect)
    XCTAssertEqual(out.streak.week.last?.progress, 1)
    XCTAssertEqual(out.streak.week.first?.status, .perfect)
    XCTAssertEqual(out.streak.line, "Keep going")
  }

  func testAlreadyPerfectStreakIsNotCountedTwice() {
    let b = block([habit(1, state: .done), habit(2, state: .done)], perfectToday: true, count: 5, health: .healthy)
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: strings, outbox: [action(.complete, 2)])
    XCTAssertEqual(out.streak.count, 5)
  }

  func testOlderSnapshotWithoutLabelsKeepsTheAppsLabel() {
    let noLabels = WidgetSnapshot.Strings(
      dayStreak: "", daysStreak: "", day: "", days: "", dayComplete: "", dayCompleteBody: "", nothingToday: "",
      noHabits: "")
    var b = block([habit(1), habit(2)])
    b.upNext[.morning]?.label = "Jutro"
    let out = WatchOverlay.applyForWidgets(b, day: day, strings: noLabels, outbox: [action(.complete, 1)])
    XCTAssertEqual(out.upNext[.morning]?.label, "Jutro")
  }

  func testMidnightPruneDropsYesterdayFromTheOutboxOnly() throws {
    let snapshot = try XCTUnwrap(
      WidgetSnapshot.decode(
        """
        {"v":1,"dayKey":"2026-12-21","nextDayStartsAt":"2026-12-22T00:00:00.000",
         "today":{"habits":[]},"tomorrow":{"habits":[]},"watchAcks":["acked"]}
        """, calendar: calendar))
    let outbox = [
      action(.complete, 1),  // yesterday
      WatchAction(id: "acked", type: .complete, habitId: 2, day: "2026-12-21", calendar: calendar),
      action(.complete, 3, day: "2026-12-21"),
    ]
    let kept = WatchOverlay.prune(outbox, snapshot: snapshot, shownDay: "2026-12-21")
    XCTAssertEqual(kept.map(\.habitId), [3])
  }

  func testActionJSONRoundTrip() throws {
    let a = WatchAction(id: "X", type: .uncomplete, habitId: 1_795_574_050_137_094, day: day, calendar: calendar)
    let back = try XCTUnwrap(WatchAction(json: a.json))
    XCTAssertEqual(back, a)
    XCTAssertNil(WatchAction(json: ["id": "x"]))
  }

  // MARK: Toggle

  private func toggleSnapshot() throws -> WidgetSnapshot {
    try XCTUnwrap(
      WidgetSnapshot.decode(
        """
        {"v":1,"dayKey":"2026-12-20","nextDayStartsAt":"2026-12-21T00:00:00.000",
         "today":{"habits":[
           {"id":1,"category":2,"state":"todo","log":{"type":null}},
           {"id":2,"category":2,"state":"partial","progress":0.4,"log":{"type":"amount","target":10,"value":4}},
           {"id":3,"category":2,"state":"done","completed":true},
           {"id":4,"category":2,"state":"todo","log":{"type":"amount","target":5000,"healthLinked":true}},
           {"id":5,"category":2,"state":"todo","log":{"type":"timeOfDay"}}],
           "ring":[1,2,3,4,5]},
         "tomorrow":{"habits":[{"id":1,"category":2,"state":"todo"}],"ring":[1]},
         "watchAcks":[]}
        """, calendar: calendar))
  }

  private func at(_ s: String) -> Date { WidgetSnapshot.parseLocalDateTime(s, calendar: calendar)! }

  func testToggleDirection() throws {
    let s = try toggleSnapshot()
    let now = at("2026-12-20T09:00:00.000")
    func toggle(_ id: Int64, _ outbox: [WatchAction] = [], day: String = "2026-12-20") -> WatchAction? {
      WatchOverlay.toggleAction(snapshot: s, outbox: outbox, habitId: id, day: day, now: now, calendar: calendar)
    }
    XCTAssertEqual(toggle(1)?.type, .complete)
    XCTAssertEqual(toggle(1)?.day, "2026-12-20")
    XCTAssertEqual(toggle(2)?.type, .complete)
    XCTAssertEqual(toggle(3)?.type, .uncomplete)
    // a second tap before the widget redrew: decided on the overlaid state
    XCTAssertEqual(toggle(1, [action(.complete, 1)])?.type, .uncomplete)
    // read-only and unknown habits queue nothing
    XCTAssertNil(toggle(4))
    XCTAssertNil(toggle(5))
    XCTAssertNil(toggle(99))
    // a row drawn for another day queues nothing
    XCTAssertNil(toggle(1, day: "2026-12-19"))
  }

  func testToggleAfterMidnightUsesTomorrow() throws {
    let s = try toggleSnapshot()
    let now = at("2026-12-21T00:30:00.000")
    XCTAssertNil(
      WatchOverlay.toggleAction(snapshot: s, outbox: [], habitId: 1, day: "2026-12-20", now: now, calendar: calendar))
    let a = WatchOverlay.toggleAction(
      snapshot: s, outbox: [], habitId: 1, day: "2026-12-21", now: now, calendar: calendar)
    XCTAssertEqual(a?.type, .complete)
    XCTAssertEqual(a?.day, "2026-12-21")
  }

  // MARK: WidgetActionStore

  private func tempStore() throws -> WidgetActionStore {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
    return WidgetActionStore(directory: dir)
  }

  func testStoreAppendPeekRemove() throws {
    let store = try tempStore()
    XCTAssertTrue(store.pending().isEmpty)
    let a = action(.complete, 1).json
    let b = action(.uncomplete, 2).json
    store.append(a)
    store.append(a)  // duplicate id
    store.append(b)
    XCTAssertEqual(store.pending().compactMap { $0["id"] as? String }, [a["id"] as! String, b["id"] as! String])
    XCTAssertEqual(store.outbox().count, 2)

    store.removePending(ids: [a["id"] as! String])
    XCTAssertEqual(store.pending().compactMap { $0["id"] as? String }, [b["id"] as! String])
    // the outbox waits for the snapshot's acks, not the drain
    XCTAssertEqual(store.outbox().count, 2)

    store.pruneOutbox { ($0["id"] as? String) != (b["id"] as! String) }
    XCTAssertEqual(store.outbox().compactMap { $0["id"] as? String }, [a["id"] as! String])
    store.removePending(ids: [b["id"] as! String])
    XCTAssertTrue(store.pending().isEmpty)
  }

  func testStoreCapsAndIgnoresBadActions() throws {
    let store = try tempStore()
    store.append(["type": "complete"])  // no id
    XCTAssertTrue(store.pending().isEmpty)
    for i in 0..<(WidgetActionStore.maxOutbox + 5) {
      store.append(["id": "a\(i)", "v": 1, "type": "complete", "habitId": i, "day": day, "at": ""])
    }
    XCTAssertEqual(store.outbox().count, WidgetActionStore.maxOutbox)
    XCTAssertEqual(store.outbox().first?["id"] as? String, "a5")
    XCTAssertEqual(store.pending().count, WidgetActionStore.maxOutbox + 5)
  }

  func testStoreSurvivesACorruptFile() throws {
    let store = try tempStore()
    try Data("not json".utf8).write(
      to: store.directory.appendingPathComponent(WidgetActionStore.pendingFileName))
    XCTAssertTrue(store.pending().isEmpty)
    store.append(action(.complete, 1).json)
    XCTAssertEqual(store.pending().count, 1)
  }
}
