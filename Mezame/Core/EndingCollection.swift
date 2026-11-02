import Foundation

public struct EndingRecord: Codable, Equatable, Sendable {
    public var firstAt: Date
    public var count: Int
    public var bestElapsed: Double
}

public struct WakeLog: Codable, Equatable, Sendable {
    public var date: Date
    public var scenario: ScenarioID
    public var endingID: String
    public var elapsed: Double
}

/// Endings the user has met. Only real alarms are recorded unless the test setting says otherwise.
public struct EndingCollection: Codable, Equatable, Sendable {
    public var records: [String: EndingRecord] = [:]
    public var history: [WakeLog] = []

    public init() {}

    public func has(_ id: String) -> Bool { records[id] != nil }

    public func found(in scenario: Scenario) -> Int { scenario.endings.filter { has($0.id) }.count }

    public var total: Int { records.count }

    /// Records a wake. Returns true when this ending is new.
    @discardableResult
    public mutating func record(ending: Ending, scenario: ScenarioID, at date: Date, elapsed: Double) -> Bool {
        let isNew = records[ending.id] == nil
        if var old = records[ending.id] {
            old.count += 1
            old.bestElapsed = min(old.bestElapsed, elapsed)
            records[ending.id] = old
        } else {
            records[ending.id] = EndingRecord(firstAt: date, count: 1, bestElapsed: elapsed)
        }
        history.append(WakeLog(date: date, scenario: scenario, endingID: ending.id, elapsed: elapsed))
        if history.count > 400 { history.removeFirst(history.count - 400) }
        return isNew
    }
}
