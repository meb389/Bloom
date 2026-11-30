import Foundation
import StoreKit

/// One-time "buy us a coffee" tips, sold as consumable In-App Purchases
/// (Apple requires IAP for tipping an app's own developer).
///
/// Before release, create consumable products with these exact IDs in App Store Connect.
/// For local testing, run from Xcode: the shared "Bloom" scheme uses Tips.storekit.
enum Tip: String, CaseIterable {
    case espresso = "com.mb.brewjournal.tip.espresso"
    case pourOver = "com.mb.brewjournal.tip.pourover"
    case bag = "com.mb.brewjournal.tip.bag"

    var symbol: String {
        switch self {
        case .espresso: "cup.and.saucer.fill"
        case .pourOver: "drop.fill"
        case .bag: "bag.fill"
        }
    }

    /// Shown when the App Store hasn't returned the product (e.g. the IDs aren't set up yet).
    var fallbackName: String {
        switch self {
        case .espresso: "A shot of espresso"
        case .pourOver: "A pour-over"
        case .bag: "A whole bag of beans"
        }
    }

    var fallbackBlurb: String {
        switch self {
        case .espresso: "A quick jolt of thanks"
        case .pourOver: "Slowly bloomed gratitude"
        case .bag: "Keeps the grinder humming for weeks"
        }
    }

    var fallbackPrice: String {
        switch self {
        case .espresso: "$1.99"
        case .pourOver: "$4.99"
        case .bag: "$9.99"
        }
    }
}

@MainActor
@Observable
final class TipJar {
    static let shared = TipJar()

    enum LoadState { case idle, loading, loaded, unavailable }
    enum PurchaseOutcome { case thanked, cancelled, pending, failed }

    private(set) var products: [String: Product] = [:]
    private(set) var loadState: LoadState = .idle
    private(set) var purchasing: Tip?
    private var updatesTask: Task<Void, Never>?

    /// Call once at launch so any tips finished outside the app (e.g. after Ask to Buy) get closed out.
    func startListening() {
        guard updatesTask == nil else { return }
        updatesTask = Task {
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
            }
        }
    }

    func load() async {
        guard loadState != .loading, loadState != .loaded else { return }
        loadState = .loading
        do {
            let fetched = try await Product.products(for: Tip.allCases.map(\.rawValue))
            products = Dictionary(uniqueKeysWithValues: fetched.map { ($0.id, $0) })
            loadState = fetched.isEmpty ? .unavailable : .loaded
        } catch {
            loadState = .unavailable
        }
    }

    func purchase(_ tip: Tip) async -> PurchaseOutcome {
        guard let product = products[tip.rawValue] else { return .failed }
        purchasing = tip
        defer { purchasing = nil }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()   // consumable: nothing to unlock, just say thanks
                return .thanked
            case .success(.unverified):
                return .failed
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }
}
