#if DEBUG
import SwiftUI

/// Plays the app by itself so real screens can be recorded for the store page and videos
/// (see Tools/record_app.sh). Debug builds only: a release build contains none of this.
///
/// Launch arguments: `-demo ring -story dark -wake 24.9 -clock 6:30 -have isekai_3:14 -slow 4 -segs 0:0,0.6:0.6,0.9:20`
/// `segs` says how far the ring is (seconds) at each moment of the finished video, so long waits are skipped;
/// `slow` stretches that video while filming, because the simulator draws too few frames in real time.
/// Other scenes for still pictures: `home`, `off`, `setup`, `collection`, `offer` (a story not bought yet),
/// `still -at 17` (ringing for 17 seconds), `end -ending dark_2`, `card -ending dark_2` (the shared picture).
@MainActor
enum Demo {
    private static var args: UserDefaults { .standard }
    static let scene = UserDefaults.standard.string(forKey: "demo")
    static var active: Bool { scene != nil }
    private static var story: ScenarioID { args.string(forKey: "story").flatMap(ScenarioID.init(rawValue:)) ?? .dark }
    private static var wake: Double { args.double(forKey: "wake") }

    /// The ring starts on a whole minute, so the clock on screen and the seconds agree.
    private static let ringStart = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 60).rounded(.down) * 60)
    static let slow = max(1, UserDefaults.standard.double(forKey: "slow"))
    private static let segs = (UserDefaults.standard.string(forKey: "segs") ?? "0:\(UserDefaults.standard.double(forKey: "at"))").split(separator: ",")
        .map { $0.split(separator: ":").compactMap { Double($0) } }
    private static var begin: Date?
    static var filming: Bool { scene == "ring" }
    /// Hundredths of a second into the finished video.
    static var frame: Int { min(1023, begin.map { Int(Date().timeIntervalSince($0) / slow * 100) } ?? 0) }

    /// The time to show while filming a ring, or in a still of one.
    static var now: Date? {
        guard filming || scene == "still" else { return nil }
        let t = begin.map { Date().timeIntervalSince($0) / slow } ?? 0
        guard let i = segs.lastIndex(where: { $0[0] <= t }) else { return ringStart }
        let a = segs[i], b = i + 1 < segs.count ? segs[i + 1] : [a[0] + 1, a[1] + 1]
        return ringStart.addingTimeInterval(a[1] + (t - a[0]) / (b[0] - a[0]) * (b[1] - a[1]))
    }
    private static var taps: [[Double]] = []

    /// Sets the clock and the saved state before the store reads them.
    static func prepare() {
        guard active else { return }
        let clock = (args.string(forKey: "clock") ?? "6:30").split(separator: ":").compactMap { Int($0) }
        let base = ringStart
        var shift = (clock[0] * 3600 + clock[1] * 60 - Int(base.timeIntervalSince1970) / 60 * 60 % 86400) % 86400
        if shift > 43200 { shift -= 86400 } else if shift < -43200 { shift += 86400 }
        NSTimeZone.default = TimeZone(secondsFromGMT: shift) ?? .current

        Repository.plan = AlarmPlan(weekdays: [1, 2, 3, 4, 5, 6, 7], enabled: scene != "off", scenario: scene == "offer" ? .dark : story)
        var collection = EndingCollection()
        let have = (args.string(forKey: "have") ?? "").split(separator: ",").map { $0.split(separator: ":") }
        let today = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: base) ?? base
        for (i, item) in have.enumerated() where item.count == 2 {
            let ago = have.count - i - (scene == "ring" ? 0 : 1), seconds = Double(item[1]) ?? 0
            collection.records[String(item[0])] = EndingRecord(
                firstAt: today.addingTimeInterval(seconds - Double(ago) * 86400), count: 1, bestElapsed: seconds)
        }
        Repository.collection = collection
        try? FileManager.default.removeItem(at: logURL)
        try? FileManager.default.removeItem(at: readyURL)
    }

    static func run(_ store: AppStore) async {
        var instant = Transaction()
        instant.disablesAnimations = true
        defer { Task { try? await Task.sleep(for: .seconds(3)); try? Data().write(to: readyURL) } }
        switch scene {
        case "collection": withTransaction(instant) { store.path = [.collection] }
        case "setup": withTransaction(instant) { store.path = [.setup] }
        case "offer": withTransaction(instant) { store.path = [.story(story)] }
        case "still", "end":
            guard let scenario = store.scenario(story) else { return }
            begin = Date()
            store.ring = RingSession(alarmID: nil, scenario: scenario, ringStart: ringStart, snoozes: 0, isTest: false)
        case "ring":
            // A plain green screen until the moment of the ring marks 0 seconds in the recording.
            DemoCover.State.shared.on = true
            try? await Task.sleep(for: .seconds(3))
            guard let scenario = store.scenario(story) else { return }
            withTransaction(instant) {
                store.ring = RingSession(alarmID: nil, scenario: scenario, ringStart: ringStart, snoozes: 0, isTest: false)
            }
        default: break
        }
    }

    /// Starts the filmed clock and clears the mini-game so that the wake lands on `-wake` seconds.
    static func autoplay(_ game: MiniGame) {
        guard scene == "ring" else { return }
        begin = Date()
        let gap = game.kind == .seal ? 0.29 : game.period, count = game.kind == .seal ? 12 : MiniGame.timingGoal
        Task { @MainActor in
            var due = (0..<count).map { wake - 0.9 - Double(count - 1 - $0) * gap }
            while !game.done, !due.isEmpty {
                while let next = due.first, Pace.now.timeIntervalSince(ringStart) >= next, !game.done {
                    due.removeFirst()
                    taps.append([next, game.target.x, game.target.y])
                    game.demoHit()
                }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    static func card(_ store: AppStore) -> WakeResult? {
        guard scene == "card", let scenario = store.scenario(story), let start = Calendar.current.dateInterval(of: .minute, for: Date())?.start else { return nil }
        return result(RingSession(alarmID: nil, scenario: scenario, ringStart: start, snoozes: 0, isTest: false))
    }

    /// `end`: the ending to open with, without playing the ring first.
    static func result(_ session: RingSession) -> WakeResult? {
        guard scene == "end" || scene == "card", let e = session.scenario.endings.first(where: { $0.id == args.string(forKey: "ending") }) else { return nil }
        let seconds = [94.0, 66, 24, 14][e.rank]
        return WakeResult(scenario: session.scenario, ending: e, elapsed: seconds, score: GameScore(hits: 5, perfects: 4, taps: 6, label: "ピッタリ 4 / 5"),
                          isNew: true, recorded: true, wokeAt: (Calendar.current.dateInterval(of: .minute, for: session.ringStart)?.start ?? session.ringStart).addingTimeInterval(seconds))
    }

    private static var logURL: URL { URL.documentsDirectory.appending(path: "demo.json") }

    /// Appears three seconds after the scene does: the recording script waits for it before taking a picture.
    private static var readyURL: URL { URL.documentsDirectory.appending(path: "demo-ready") }

    /// Tells the recording script when the wake happened and where the taps were.
    static func finished(_ result: WakeResult) {
        guard active else { return }
        let log: [String: Any] = ["elapsed": result.elapsed, "ending": result.ending.id, "taps": taps]
        try? JSONSerialization.data(withJSONObject: log).write(to: logURL)
    }
}

/// The video's clock as a bar code on the last points of the screen, where the finished video has already cut the
/// phone off. The simulator stalls now and then, so this is the only sure way to know what a recorded frame shows.
/// Read by Marketing/short02/timecode.py.
struct TimeStrip: View {
    var body: some View {
        TimelineView(.animation) { _ in
            let n = Demo.frame
            HStack(spacing: 0) {
                ForEach(0..<12, id: \.self) { i in
                    (i == 0 || (i < 11 && n >> (i - 1) & 1 == 1) ? Color.white : Color.black).frame(width: 16, height: 6)
                }
            }
        }
        .frame(width: 192, height: 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct DemoCover: View {
    @MainActor final class State: ObservableObject {
        static let shared = State()
        @Published var on = false
    }
    @ObservedObject private var state = State.shared
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if state.on { Color(red: 0, green: 1, blue: 0).ignoresSafeArea() }
        if let result = Demo.card(store) { ZStack { Color.gray; ShareCard(result: result) }.ignoresSafeArea() }
    }
}
#endif
