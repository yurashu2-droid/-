import Combine
import Foundation
import StoreKit

enum StoryStoreError: LocalizedError {
    case unavailable, unverified
    var errorDescription: String? {
        switch self {
        case .unavailable: return "App Storeから物語の情報を読み込めませんでした。通信を確認して、もう一度お試しください。"
        case .unverified: return "購入を確認できませんでした。時間をおいて「購入を復元」をお試しください。"
        }
    }
}

/// One-time story purchases with StoreKit 2. No server and no account: the App Store keeps the receipts.
@MainActor
final class StoryStore: ObservableObject {
    enum Outcome { case owned, pending, cancelled }

    @Published private(set) var access = StoryAccess(owned: Repository.ownedStories)
    @Published private(set) var products: [String: Product] = [:]
    private var updates: Task<Void, Never>?

    /// Call once at launch. Also catches purchases approved later or made on another device.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await update in StoreKit.Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    await self?.refresh()
                }
            }
        }
        await refresh()
        await loadProducts()
    }

    func loadProducts() async {
        guard products.count < StoryAccess.allProductIDs.count,
              let found = try? await Product.products(for: StoryAccess.allProductIDs) else { return }
        products = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func price(of id: ScenarioID) -> String? {
        StoryAccess.productID(for: id).flatMap { products[$0]?.displayPrice }
    }

    func buy(_ id: ScenarioID) async throws -> Outcome {
        guard let productID = StoryAccess.productID(for: id) else { return .owned }
        await loadProducts()
        guard let product = products[productID] else { throw StoryStoreError.unavailable }
        switch try await product.purchase() {
        case .success(.verified(let transaction)):
            await transaction.finish()
            await refresh()
            return .owned
        case .success(.unverified): throw StoryStoreError.unverified
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }

    /// Returns how many stories are unlocked afterwards.
    func restore() async throws -> Int {
        try await StoreKit.AppStore.sync()
        await refresh()
        return access.owned.count
    }

    private func refresh() async {
        var owned: Set<String> = []
        for await entitlement in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement, transaction.revocationDate == nil,
               StoryAccess.scenario(for: transaction.productID) != nil {
                owned.insert(transaction.productID)
            }
        }
        access = StoryAccess(owned: owned)
        Repository.ownedStories = owned
    }
}
