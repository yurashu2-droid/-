import Foundation

public enum ScenarioID: String, Codable, CaseIterable, Sendable, Identifiable {
    case dark, isekai, hero
    public var id: String { rawValue }
}

public enum MiniGameKind: String, Codable, Sendable {
    /// Tap when the friend's fist lands (shrinking ring meets the target).
    case punch
    /// Tap on the heartbeat to restart the heart.
    case heartbeat
    /// Mash the glowing crack to break the seal.
    case seal
}

/// One subtitle line of the alarm drama. `t` and `dur` are the real positions in the mixed audio.
public struct Cue: Codable, Equatable, Sendable {
    public var t: Double
    public var dur: Double
    public var who: String
    public var text: String
}

public struct Ending: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    /// 3 = rarest (woke earliest) … 0 = never woke.
    public var rank: Int
    public var kanji: String
    public var title: String
    public var hint: String
    public var quote: String
    public var lines: [String]
    public var clipLength: Double
    /// The name you go by for the rest of the day, e.g. 「鉄拳に目覚めし者」.
    public var alias: String

    public var stars: String { rank == 0 ? "─" : String(repeating: "★", count: rank) }
}

public struct Scenario: Codable, Equatable, Identifiable, Sendable {
    public var id: ScenarioID
    public var title: String
    public var latin: String
    public var tagline: String
    public var pitch: String
    public var cast: String
    /// Reading shown above the title, and the title in a few letters.
    public var ruby: String
    public var short: String
    /// Home: the line under the clock and the words on the try-it button.
    public var dawn: String
    public var dare: String
    /// Ring: the button, what to do with it, and the words for snoozing.
    public var strike: String
    public var strikeHint: String
    public var snooze: String
    /// The awakening call that cuts in when each zone begins (★★★ → overslept), and the one on waking.
    public var calls: [String]
    public var awake: String
    /// What happens when the ★★★, ★★ and ★ zones run out, and the two lines after that.
    public var fates: [String]
    public var late: [String]
    /// The four endings in one word, in the same order as `calls`.
    public var marks: [String]
    public var minigame: MiniGameKind
    public var length: Double
    public var loopFrom: Double
    /// Upper bounds (seconds after the alarm rang) of the ★★★, ★★ and ★ zones.
    public var zones: [Double]
    public var cues: [Cue]
    public var endings: [Ending]

    public func ending(rank: Int) -> Ending? { endings.first { $0.rank == rank } }

    /// 0 = ★★★ … 3 = overslept. A snoozed morning starts from ★ (see `WakeJudge`).
    public func stage(elapsed: Double, snoozes: Int) -> Int {
        3 - WakeJudge.rank(elapsed: elapsed, zones: zones, snoozes: snoozes)
    }

    /// The headline of the ring screen: 「あと三秒で、」「殴られる。」
    public func fate(elapsed: Double, snoozes: Int) -> [String] {
        let now = stage(elapsed: elapsed, snoozes: snoozes)
        guard now < 3 else { return late }
        return ["あと\(Self.kanji(Int((zones[now] - elapsed).rounded(.up))))秒で、", fates[now]]
    }

    /// 1…99 in kanji numerals.
    static func kanji(_ n: Int) -> String {
        let digits = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
        guard (1...99).contains(n) else { return "\(n)" }
        return (n < 10 ? "" : (n < 20 ? "" : digits[n / 10]) + "十") + digits[n % 10]
    }

    /// Position in the drama audio for a given time since the ring started.
    /// After the end it keeps looping the late section so the drama never goes silent.
    public func dramaTime(elapsed: Double) -> Double {
        guard elapsed >= length else { return max(0, elapsed) }
        let loop = max(1, length - loopFrom)
        return loopFrom + (elapsed - length).truncatingRemainder(dividingBy: loop)
    }

    /// The line being spoken (or the last one spoken) and the one before it.
    public func subtitle(at dramaTime: Double) -> (current: Cue?, previous: Cue?) {
        guard let index = cues.lastIndex(where: { $0.t <= dramaTime + 0.05 }) else { return (nil, nil) }
        return (cues[index], index > 0 ? cues[index - 1] : nil)
    }
}

public struct ScenarioBook: Codable, Equatable, Sendable {
    public var scenarios: [Scenario]

    public init(scenarios: [Scenario]) { self.scenarios = scenarios }

    public static func decode(_ data: Data) throws -> ScenarioBook {
        let book = try JSONDecoder().decode(ScenarioBook.self, from: data)
        guard !book.scenarios.isEmpty,
              book.scenarios.allSatisfy({ $0.zones.count == 3 && $0.fates.count == 3 && $0.late.count == 2
                  && $0.calls.count == 4 && $0.marks.count == 4 && $0.endings.count == 4 })
        else { throw ModelError.brokenContent }
        return book
    }

    public subscript(id: ScenarioID) -> Scenario? { scenarios.first { $0.id == id } }
    public var totalEndings: Int { scenarios.reduce(0) { $0 + $1.endings.count } }
}

public enum ModelError: Error, Equatable {
    case invalidTime, invalidWeekdays, brokenContent
}
