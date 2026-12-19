import Foundation
import StoreKit
import Observation

/// Trinkgeld als In-App-Kauf („Verbrauchsartikel“) wie in der App Regal: drei Stufen, kein Freischalten von Funktionen.
/// Die Produkt-IDs hängen an der Bundle-ID: `<Bundle-ID>.tip.small`, `.tip.medium`, `.tip.large`.
/// StoreKit liefert nur in einer App-Store-Version (oder in Xcode mit der StoreKit-Konfiguration `Nucleon.storekit`) Produkte;
/// sonst bleibt der Zustand `unavailable` und die Oberfläche erklärt das.
@MainActor
@Observable
final class TipJar {
    static let shared = TipJar()

    enum State: Equatable {
        case idle, loading, ready, unavailable, buying, thanks, pending
        case failed(String)
    }

    private(set) var products: [Product] = []
    private(set) var state: State = .idle

    static let tiers = ["small", "medium", "large"]

    static var productIDs: [String] {
        let base = Bundle.main.bundleIdentifier ?? "nucleon"
        return tiers.map { "\(base).tip.\($0)" }
    }

    func load() async {
        guard state != .loading, state != .buying else { return }
        state = .loading
        do {
            let list = try await Product.products(for: Self.productIDs)
            products = list.sorted { $0.price < $1.price }
            state = products.isEmpty ? .unavailable : .ready
        } catch {
            products = []
            state = .unavailable
        }
    }

    func buy(_ product: Product) async {
        state = .buying
        do {
            switch try await product.purchase() {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    state = .thanks
                case .unverified(_, let error):
                    state = .failed(error.localizedDescription)
                }
            case .userCancelled:
                state = .ready
            case .pending:
                state = .pending
            @unknown default:
                state = .ready
            }
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}
