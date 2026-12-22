import Combine
import Foundation
import SwiftUI

/// One ring of the alarm, from the first sound to the cleared mini-game.
struct RingSession: Identifiable, Equatable {
    let id = UUID()
    var alarmID: UUID?
    var scenario: Scenario
    var ringStart: Date
    var snoozes: Int
    var isTest: Bool
    /// Trying a story from the picker, bought or not. Never recorded or snoozed.
    var isPreview = false
}

struct WakeResult: Equatable {
    var scenario: Scenario
    var ending: Ending
    var elapsed: Double
    var score: GameScore
    var isNew: Bool
    var recorded: Bool
    var wokeAt: Date
}

enum Route: Hashable { case select, setup, collection }

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var book: ScenarioBook?
    @Published private(set) var plan: AlarmPlan
    @Published private(set) var collection: EndingCollection
    @Published var settings: AppSettings {
        didSet { Repository.settings = settings; Haptics.enabled = settings.haptics }
    }
    @Published var ring: RingSession?
    @Published var path: [Route] = []
    @Published var errorMessage: String?
    @Published var notice: String?
    @Published var busy = false

    let alarms = AlarmService()
    let audio = AudioDirector()
    let stories = StoryStore()
    private var storiesChanged: AnyCancellable?
    private var observer: NSObjectProtocol?

    init() {
        #if DEBUG
        Demo.prepare()
        #endif
        plan = Repository.plan
        collection = Repository.collection
        settings = Repository.settings
        if let url = Bundle.main.url(forResource: "scenarios", withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            book = try? ScenarioBook.decode(data)
        }
        Haptics.enabled = settings.haptics
        storiesChanged = stories.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    var scenarios: [Scenario] { book?.scenarios ?? [] }
    var current: Scenario? { book?[plan.scenario] ?? scenarios.first }
    func scenario(_ id: ScenarioID) -> Scenario? { book?[id] }

    // MARK: lifecycle

    func start() async {
        alarms.observe()
        observer = NotificationCenter.default.addObserver(forName: WakeMailbox.changed, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.openPendingWake() }
        }
        becameActive()
        await stories.start()
    }

    func becameActive() {
        retireFinishedOneShot()
        openPendingWake()
    }

    /// A one-time alarm that already rang should show as off.
    private func retireFinishedOneShot() {
        guard plan.enabled, plan.weekdays.isEmpty, let date = plan.oneShotDate, date < Date().addingTimeInterval(-60) else { return }
        plan.enabled = false
        plan.oneShotDate = nil
        Repository.plan = plan
    }

    private func openPendingWake() {
        guard ring == nil, let pending = WakeMailbox.pop(), let scenario = book?[pending.scenario] else { return }
        alarms.silence(id: pending.alarmID)
        path = []
        ring = RingSession(alarmID: pending.alarmID, scenario: scenario, ringStart: pending.ringStart,
                           snoozes: pending.snoozes, isTest: pending.isTest)
    }

    // MARK: alarm plan

    @discardableResult
    func save(_ proposed: AlarmPlan) async -> Bool {
        guard let scenario = book?[proposed.scenario] else { return false }
        guard stories.access.canSave(proposed.scenario, replacing: plan.scenario) else {
            errorMessage = "「\(scenario.title)」をアラームに使うには、購入が必要です。"
            return false
        }
        busy = true
        defer { busy = false }
        let old = plan
        var next = proposed
        if next.weekdays.isEmpty { next.oneShotDate = nil }
        alarms.cancel(id: old.id)
        do {
            next = try await alarms.schedule(next, scenario: scenario)
            plan = next
            Repository.plan = next
            if next.enabled, let fire = next.nextFire() { notice = "\(Self.relative(fire))に鳴ります" }
            return true
        } catch {
            // Put the previous alarm back so a failed edit never leaves the user without one.
            if old.enabled, let oldScenario = book?[old.scenario] { _ = try? await alarms.schedule(old, scenario: oldScenario) }
            errorMessage = error.localizedDescription
            return false
        }
    }

    func choose(_ id: ScenarioID) async {
        var next = plan
        next.scenario = id
        await save(next)
    }

    func setEnabled(_ on: Bool) async {
        var next = plan
        next.enabled = on
        await save(next)
    }

    // MARK: stories

    /// Returns true when the story can be used as an alarm afterwards.
    func buy(_ id: ScenarioID) async -> Bool {
        guard let title = book?[id]?.title else { return false }
        busy = true
        defer { busy = false }
        do {
            switch try await stories.buy(id) {
            case .owned: return true
            case .pending: notice = "承認待ちです。承認されると「\(title)」が使えるようになります。"
            case .cancelled: break
            }
        } catch { errorMessage = error.localizedDescription }
        return false
    }

    func restorePurchases() async {
        busy = true
        defer { busy = false }
        do {
            let count = try await stories.restore()
            notice = count > 0 ? "\(count)つの物語を復元しました" : "復元できる購入はありませんでした"
        } catch { errorMessage = "購入を復元できませんでした。通信を確認して、もう一度お試しください。" }
    }

    /// Rings a story inside the app so it can be tried before buying.
    func preview(_ id: ScenarioID) {
        guard let scenario = book?[id] else { return }
        ring = RingSession(alarmID: nil, scenario: scenario, ringStart: Date(), snoozes: 0, isTest: true, isPreview: true)
    }

    // MARK: rings

    /// Plays the ring right now inside the app (nothing is recorded unless the setting allows it).
    func testNow() {
        guard let scenario = current else { return }
        ring = RingSession(alarmID: nil, scenario: scenario, ringStart: Date(), snoozes: 0, isTest: true)
    }

    /// Registers a real system alarm 10 seconds from now, to check the lock-screen behaviour.
    func testSystemAlarm() async {
        guard let scenario = current else { return }
        do {
            try await alarms.scheduleOneShot(after: 10, scenario: scenario, isTest: true, snoozes: 0)
            notice = "10秒後に鳴ります。画面をロックして待ってください。"
        } catch { errorMessage = error.localizedDescription }
    }

    var canSnooze: Bool { ring?.isPreview != true && (ring?.snoozes ?? 0) < WakeJudge.maxSnoozes }

    func snooze() async {
        guard let session = ring else { return }
        audio.stopAll()
        ring = nil
        do {
            try await alarms.scheduleOneShot(after: 300, scenario: session.scenario, isTest: session.isTest,
                                             snoozes: session.snoozes + 1)
            notice = "5分後にもう一度鳴ります（あと\(WakeJudge.maxSnoozes - session.snoozes - 1)回）"
        } catch { errorMessage = error.localizedDescription }
    }

    func finish(_ session: RingSession, score: GameScore) -> WakeResult? {
        let now = Date()
        let elapsed = now.timeIntervalSince(session.ringStart)
        let rank = WakeJudge.rank(elapsed: elapsed, zones: session.scenario.zones, snoozes: session.snoozes)
        guard let ending = session.scenario.ending(rank: rank) else { return nil }
        let recorded = !session.isPreview && (!session.isTest || settings.recordTests)
        var isNew = !collection.has(ending.id)
        if recorded {
            isNew = collection.record(ending: ending, scenario: session.scenario.id, at: now, elapsed: elapsed)
            Repository.collection = collection
        }
        if let id = session.alarmID, WakeMailbox.registered(id: id)?.plan?.weekdays.isEmpty == true, id != plan.id {
            WakeMailbox.remove(id)
        }
        let result = WakeResult(scenario: session.scenario, ending: ending, elapsed: elapsed, score: score,
                                isNew: isNew, recorded: recorded, wokeAt: now)
        #if DEBUG
        Demo.finished(result)
        #endif
        return result
    }

    func closeRing(showCollection: Bool = false) {
        audio.stopAll()
        let wasPreview = ring?.isPreview == true
        ring = nil
        if !wasPreview { path = showCollection ? [.collection] : [] }
    }

    func resetCollection() {
        collection = EndingCollection()
        Repository.collection = collection
    }

    // MARK: labels

    static func relative(_ date: Date) -> String {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "H:mm"
        let day = cal.isDateInToday(date) ? "今日" : cal.isDateInTomorrow(date) ? "明日" : {
            let d = DateFormatter(); d.locale = Locale(identifier: "ja_JP"); d.dateFormat = "M月d日(E)"; return d.string(from: date)
        }()
        return "\(day) \(f.string(from: date))"
    }

    func nextFireLabel(now: Date = Date()) -> String {
        guard plan.enabled, let fire = plan.nextFire(after: now) else { return "アラームはオフです" }
        let d = DateFormatter()
        d.locale = Locale(identifier: "ja_JP")
        d.dateFormat = "M月d日（E）"
        let day = Calendar.current.isDateInToday(fire) ? "今日" : Calendar.current.isDateInTomorrow(fire) ? "明日" : ""
        let mins = Int(fire.timeIntervalSince(now) / 60)
        return "\(day) \(d.string(from: fire))・あと \(mins / 60)時間\(mins % 60)分"
    }
}
