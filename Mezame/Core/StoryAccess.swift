import Foundation

/// Which stories may be set as an alarm. The first one is free, the others are one-time purchases.
/// Kept free of StoreKit so the rules can be tested with `swift test`.
public struct StoryAccess: Equatable, Sendable {
    public static let freeStories: Set<ScenarioID> = [.dark]
    static let productPrefix = "com.raitoworks.mezame.wake.story."

    /// Product IDs the App Store has confirmed as bought.
    public var owned: Set<String>

    public init(owned: Set<String> = []) { self.owned = owned }

    /// The App Store product that unlocks a story, or nil when it is free.
    public static func productID(for id: ScenarioID) -> String? {
        freeStories.contains(id) ? nil : productPrefix + id.rawValue
    }

    public static func scenario(for productID: String) -> ScenarioID? {
        guard productID.hasPrefix(productPrefix) else { return nil }
        let id = ScenarioID(rawValue: String(productID.dropFirst(productPrefix.count)))
        return id.flatMap { freeStories.contains($0) ? nil : $0 }
    }

    public static var allProductIDs: [String] { ScenarioID.allCases.compactMap(productID(for:)) }

    public func canUse(_ id: ScenarioID) -> Bool {
        guard let product = Self.productID(for: id) else { return true }
        return owned.contains(product)
    }

    /// An alarm that is already set keeps its story even if the purchase can no longer be confirmed
    /// (refund, no network): the user must never lose an alarm over a purchase check.
    public func canSave(_ id: ScenarioID, replacing current: ScenarioID) -> Bool {
        id == current || canUse(id)
    }
}
