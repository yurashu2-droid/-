#if DEBUG
import SwiftUI

/// Plays the app by itself so real screens can be recorded for the store page and videos
/// (see Tools/record_app.sh). Debug builds only: a release build contains none of this.
///
/// Launch arguments: `-demo ring -story dark -wake 24 -clock 6:30 -have isekai_3:14,dark_2:24`
/// Other scenes for still pictures: `home`, `off`, `setup`, `collection`, `offer` (a story not bought yet),
/// `still -at 17` (ringing for 17 seconds), `end -ending dark_2`.
@MainActor
enum Demo {
    private static var args: UserDefaults { .standard }
    static let scene = UserDefaults.standard.string(forKey: "demo")
    static var active: Bool { scene != nil }
    private static var story: ScenarioID { args.string(forKey: "story").flatMap(ScenarioID.init(rawValue:)) ?? .dark }
    private static var wake: Double { args.double(forKey: "wake") }

    /// The ring starts on a whole minute, so the clock on screen and the seconds agree.
    private static let ringStart = Date(timeIntervalSince1970: ((Date().timeIntervalSince1970 + 5) / 60).rounded(.up) * 60)
    private static var taps: [[Double]] = []

    /// Sets the clock and the saved state before the store reads them.
    static func prepare() {
        guard active else { return }
        let clock = (args.string(forKey: "clock") ?? "6:30").split(separator: ":").compactMap { Int($0) }
        let base = scene == "ring" ? ringStart : Date().addingTimeInterval(-args.double(forKey: "at"))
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
        defer { Task { try? await Task.sleep(for: .seconds(2)); try? Data().write(to: readyURL) } }
        switch scene {
        case "collection": withTransaction(instant) { store.path = [.collection] }
        case "setup": withTransaction(instant) { store.path = [.setup] }
        case "offer": withTransaction(instant) { store.path = [.story(story)] }
        case "still", "end":
            guard let scenario = store.scenario(story) else { return }
            let start = Date().addingTimeInterval(-args.double(forKey: "at"))
            store.ring = RingSession(alarmID: nil, scenario: scenario, ringStart: start, snoozes: 0, isTest: false)
        case "ring":
            // A plain green screen until the exact moment of the ring marks 0 seconds in the recording.
            DemoCover.State.shared.on = true
            try? await Task.sleep(for: .seconds(max(0, ringStart.timeIntervalSinceNow)))
            guard let scenario = store.scenario(story) else { return }
            withTransaction(instant) {
                store.ring = RingSession(alarmID: nil, scenario: scenario, ringStart: ringStart, snoozes: 0, isTest: false)
            }
        default: break
        }
    }

    /// Clears the mini-game so that the wake lands on `-wake` seconds.
    static func autoplay(_ game: MiniGame) {
        guard scene == "ring" else { return }
        let pad = CGSize(width: 132, height: 132)
        let lead = game.kind == .seal ? 3.2 : game.period * 4
        Task { @MainActor in
            var last = -9.0
            while !game.done {
                let now = Date().timeIntervalSince(ringStart)
                let ready = game.kind == .seal ? now - last >= 0.29 : (game.phase < 0.12 && now - last > game.period * 0.6)
                if now >= wake - 0.9 - lead, ready {
                    last = now
                    let at = game.kind == .seal ? CGPoint(x: game.target.x * pad.width, y: game.target.y * pad.height)
                                                : CGPoint(x: pad.width / 2, y: pad.height / 2)
                    taps.append([now, at.x / pad.width, at.y / pad.height])
                    game.tap(at: at, in: pad)
                }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    /// `end`: the ending to open with, without playing the ring first.
    static func result(_ session: RingSession) -> WakeResult? {
        guard scene == "end", let e = session.scenario.endings.first(where: { $0.id == args.string(forKey: "ending") }) else { return nil }
        let seconds = [94.0, 66, 24, 14][e.rank]
        return WakeResult(scenario: session.scenario, ending: e, elapsed: seconds, score: GameScore(hits: 5, perfects: 4, taps: 6, label: "ピッタリ 4 / 5"),
                          isNew: true, recorded: true, wokeAt: (Calendar.current.dateInterval(of: .minute, for: session.ringStart)?.start ?? session.ringStart).addingTimeInterval(seconds))
    }

    private static var logURL: URL { URL.documentsDirectory.appending(path: "demo.json") }

    /// Appears two seconds after the scene does: the recording script waits for it before taking a picture.
    private static var readyURL: URL { URL.documentsDirectory.appending(path: "demo-ready") }

    /// Tells the recording script when the wake happened and where the taps were.
    static func finished(_ result: WakeResult) {
        guard active else { return }
        let log: [String: Any] = ["elapsed": result.elapsed, "ending": result.ending.id, "taps": taps]
        try? JSONSerialization.data(withJSONObject: log).write(to: logURL)
    }
}

struct DemoCover: View {
    @MainActor final class State: ObservableObject {
        static let shared = State()
        @Published var on = false
    }
    @ObservedObject private var state = State.shared

    var body: some View {
        if state.on { Color(red: 0, green: 1, blue: 0).ignoresSafeArea() }
    }
}
#endif
