import Foundation
import UIKit

struct AppSettings: Codable, Equatable {
    var haptics = true
    /// Lets test rings add to the collection (off by default so the collection means real mornings).
    var recordTests = false
}

/// Local-only persistence. No account, no server.
enum Repository {
    private static let planKey = "mezame.plan.v2"
    private static let collectionKey = "mezame.collection.v2"
    private static let settingsKey = "mezame.settings.v2"

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: key) }
    }

    static var plan: AlarmPlan {
        get { load(AlarmPlan.self, key: planKey) ?? AlarmPlan() }
        set { save(newValue, key: planKey) }
    }

    static var collection: EndingCollection {
        get { load(EndingCollection.self, key: collectionKey) ?? EndingCollection() }
        set { save(newValue, key: collectionKey) }
    }

    static var settings: AppSettings {
        get { load(AppSettings.self, key: settingsKey) ?? AppSettings() }
        set { save(newValue, key: settingsKey) }
    }
}

@MainActor
enum Haptics {
    static var enabled = true

    static func hit(perfect: Bool) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: perfect ? .heavy : .medium).impactOccurred()
    }

    static func soft() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
