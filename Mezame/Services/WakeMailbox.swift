import Foundation

/// A ring that the app should open into: written by the alarm intent / notification handler,
/// read by AppStore when the app becomes active.
struct PendingWake: Codable {
    var alarmID: UUID
    var scenario: ScenarioID
    /// When the alarm started ringing (best known).
    var ringStart: Date
    var snoozes: Int
    var isTest: Bool
}

/// App Intents run in the app process, so UserDefaults is enough. No App Group is needed.
enum WakeMailbox {
    static let pendingKey = "mezame.pendingWake.v2"
    static let registryKey = "mezame.registeredAlarms.v2"
    static let changed = Notification.Name("MEZAME.pendingWakeChanged")

    static func put(_ pending: PendingWake) {
        // Keep the earliest ring start if the same alarm is reported twice (alerting, then the button).
        var value = pending
        if let old = peek(), old.alarmID == pending.alarmID { value.ringStart = min(old.ringStart, pending.ringStart) }
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: pendingKey)
        DispatchQueue.main.async { NotificationCenter.default.post(name: changed, object: nil) }
    }

    static func peek() -> PendingWake? {
        guard let data = UserDefaults.standard.data(forKey: pendingKey) else { return nil }
        return try? JSONDecoder().decode(PendingWake.self, from: data)
    }

    static func pop() -> PendingWake? {
        let value = peek()
        UserDefaults.standard.removeObject(forKey: pendingKey)
        // A wake older than 30 minutes is stale (the user stopped it and went back to sleep long ago).
        guard let value, Date().timeIntervalSince(value.ringStart) < 1800 else { return nil }
        return value
    }

    static func registrations() -> [RegisteredWake] {
        guard let data = UserDefaults.standard.data(forKey: registryKey),
              let list = try? JSONDecoder().decode([RegisteredWake].self, from: data) else { return [] }
        return list
    }

    private static func save(_ list: [RegisteredWake]) {
        if let data = try? JSONEncoder().encode(list) { UserDefaults.standard.set(data, forKey: registryKey) }
    }

    static func register(_ record: RegisteredWake) {
        var list = registrations().filter { $0.id != record.id && ($0.expires.map { $0 > Date() } ?? true) }
        list.append(record)
        save(list)
    }

    static func remove(_ id: UUID) { save(registrations().filter { $0.id != id }) }

    static func registered(id: UUID) -> RegisteredWake? {
        registrations().first { $0.id == id && ($0.expires.map { $0 > Date() } ?? true) }
    }

    /// Converts an OS report ("alarm X is ringing / was tapped") into a pending wake.
    static func report(alarmID: UUID, reportedAt: Date = Date()) {
        guard let record = registered(id: alarmID) else { return }
        put(PendingWake(alarmID: alarmID, scenario: record.scenario,
                        ringStart: record.ringStart(now: reportedAt, fallback: reportedAt),
                        snoozes: record.snoozes, isTest: record.isTest))
    }
}
