import Foundation

public struct AlarmPlan: Codable, Equatable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    /// Foundation weekday numbers: Sunday = 1, Saturday = 7. Empty = once.
    public var weekdays: [Int]
    public var enabled: Bool
    public var scenario: ScenarioID
    /// Keeps an already-scheduled one-shot from moving forward on each app launch.
    public var oneShotDate: Date?

    public init(id: UUID = UUID(), hour: Int = 6, minute: Int = 30,
                weekdays: [Int] = [2, 3, 4, 5, 6], enabled: Bool = false,
                scenario: ScenarioID = .dark, oneShotDate: Date? = nil) {
        self.id = id; self.hour = hour; self.minute = minute
        self.weekdays = weekdays; self.enabled = enabled
        self.scenario = scenario; self.oneShotDate = oneShotDate
    }

    /// The bundled ~29 s opening of the drama that the system alarm rings with.
    public var soundName: String { "\(scenario.rawValue)_alarm.wav" }

    public func validate() throws {
        guard (0...23).contains(hour), (0...59).contains(minute) else { throw ModelError.invalidTime }
        guard weekdays.allSatisfy({ (1...7).contains($0) }), Set(weekdays).count == weekdays.count
        else { throw ModelError.invalidWeekdays }
    }

    public var timeLabel: String { String(format: "%d:%02d", hour, minute) }

    public var repeatLabel: String {
        if weekdays.isEmpty { return "1回だけ" }
        if Set(weekdays) == Set(2...6) { return "平日" }
        if weekdays.count == 7 { return "毎日" }
        let labels = [1: "日", 2: "月", 3: "火", 4: "水", 5: "木", 6: "金", 7: "土"]
        return [2, 3, 4, 5, 6, 7, 1].filter { weekdays.contains($0) }.compactMap { labels[$0] }.joined(separator: "・")
    }

    public func nextFire(after date: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard (try? validate()) != nil else { return nil }
        if weekdays.isEmpty {
            if let fixed = oneShotDate { return fixed > date ? fixed : nil }
            return calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: minute, second: 0),
                                     matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
        }
        return weekdays.compactMap { weekday in
            calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday),
                              matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
        }.min()
    }

    /// The most recent time this plan should have rung, if it was within `window` seconds.
    /// Used to measure "seconds since the alarm rang" when the app is opened from the lock screen.
    public func lastFire(before date: Date = Date(), window: TimeInterval = 3600, calendar: Calendar = .current) -> Date? {
        guard (try? validate()) != nil else { return nil }
        let candidates: [Date]
        if weekdays.isEmpty {
            candidates = [oneShotDate].compactMap { $0 }
        } else {
            candidates = weekdays.compactMap { weekday in
                calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday),
                                  matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .backward)
            }
        }
        return candidates.filter { $0 <= date && date.timeIntervalSince($0) <= window }.max()
    }
}

/// A persisted OS registration so a wake from the lock screen can be matched to its scenario.
public struct RegisteredWake: Codable, Equatable, Sendable {
    public var id: UUID
    public var scenario: ScenarioID
    public var isTest: Bool
    public var snoozes: Int
    public var expires: Date?
    public var plan: AlarmPlan?
    /// Exact ring time for one-shot alarms (tests and snoozes).
    public var fireDate: Date?

    public init(id: UUID, scenario: ScenarioID, isTest: Bool, snoozes: Int = 0,
                expires: Date?, plan: AlarmPlan? = nil, fireDate: Date? = nil) {
        self.id = id; self.scenario = scenario; self.isTest = isTest; self.snoozes = snoozes
        self.expires = expires; self.plan = plan; self.fireDate = fireDate
    }

    /// When this registration rang, as well as can be known.
    public func ringStart(now: Date = Date(), fallback: Date) -> Date {
        if let fireDate, fireDate <= now, now.timeIntervalSince(fireDate) < 3600 { return fireDate }
        if let fire = plan?.lastFire(before: now) { return fire }
        return fallback
    }
}
