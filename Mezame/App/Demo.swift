#if DEBUG
import SwiftUI

/// Opens the app on a chosen screen so real screens can be photographed for the store page and for checking
/// (see Tools/record_app.sh). Debug builds only: a release build contains none of this.
///
/// Launch arguments: `-demo home -story dark -clock 23:12 -have isekai_3:14,dark_2:24`
/// Scenes: `home`, `off`, `setup`, `collection`, `offer` (a story not bought yet),
/// `still -at 17` (ringing for 17 seconds), `end -ending dark_2`, `card -ending dark_2` (the shared picture).
@MainActor
enum Demo {
    private static var args: UserDefaults { .standard }
    static let scene = UserDefaults.standard.string(forKey: "demo")
    static var active: Bool { scene != nil }
    private static var story: ScenarioID { args.string(forKey: "story").flatMap(ScenarioID.init(rawValue:)) ?? .dark }

    /// Sets the clock and the saved state before the store reads them.
    static func prepare() {
        guard active else { return }
        let clock = (args.string(forKey: "clock") ?? "6:30").split(separator: ":").compactMap { Int($0) }
        let base = Date().addingTimeInterval(-args.double(forKey: "at"))
        var shift = (clock[0] * 3600 + clock[1] * 60 - Int(base.timeIntervalSince1970) / 60 * 60 % 86400) % 86400
        if shift > 43200 { shift -= 86400 } else if shift < -43200 { shift += 86400 }
        NSTimeZone.default = TimeZone(secondsFromGMT: shift) ?? .current

        Repository.plan = AlarmPlan(weekdays: [1, 2, 3, 4, 5, 6, 7], enabled: scene != "off", scenario: scene == "offer" ? .dark : story)
        var collection = EndingCollection()
        let have = (args.string(forKey: "have") ?? "").split(separator: ",").map { $0.split(separator: ":") }
        let today = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: base) ?? base
        for (i, item) in have.enumerated() where item.count == 2 {
            let ago = have.count - i - 1, seconds = Double(item[1]) ?? 0
            collection.records[String(item[0])] = EndingRecord(
                firstAt: today.addingTimeInterval(seconds - Double(ago) * 86400), count: 1, bestElapsed: seconds)
        }
        Repository.collection = collection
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
            let start = Date().addingTimeInterval(-args.double(forKey: "at"))
            store.ring = RingSession(alarmID: nil, scenario: scenario, ringStart: start, snoozes: 0, isTest: false)
        default: break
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

    /// Appears three seconds after the scene does: Tools/record_app.sh waits for it before taking a picture.
    private static var readyURL: URL { URL.documentsDirectory.appending(path: "demo-ready") }
}

/// Covers the app with the shared picture for `card`.
struct DemoCover: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if let result = Demo.card(store) { ZStack { Color.gray; ShareCard(result: result) }.ignoresSafeArea() }
    }
}
#endif
