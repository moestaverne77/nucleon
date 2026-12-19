import SwiftUI
import StoreKit

/// „Nucleon unterstützen“: freiwilliges Trinkgeld in drei Stufen. Nucleon bleibt kostenlos, es werden keine Funktionen gesperrt.
struct SupportView: View {
    @State private var jar = TipJar.shared

    /// Name nach der Sprache der App (nicht nach dem Markt, den StoreKit meldet); der Preis kommt immer von Apple.
    private func title(for product: Product) -> String {
        switch product.id.split(separator: ".").last {
        case "small": return L("Kleiner Kaffee")
        case "medium": return L("Großer Kaffee")
        case "large": return L("Kaffee und Kuchen")
        default: return product.displayName
        }
    }

    var body: some View {
        Form {
            Section {
                Text(L("Nucleon ist kostenlos und bleibt es. Wenn es dir gefällt, kannst du die Entwicklung freiwillig mit einem Trinkgeld unterstützen. Dafür wird keine Funktion freigeschaltet."))
                    .foregroundStyle(.secondary)
            }
            Section {
                switch jar.state {
                case .idle, .loading:
                    HStack { ProgressView().controlSize(.small); Text(L("Lade …")) }
                case .unavailable:
                    Text(L("Trinkgeld gibt es nur in der App-Store-Version von Nucleon."))
                        .foregroundStyle(.secondary)
                default:
                    ForEach(jar.products, id: \.id) { product in
                        Button {
                            Task { await jar.buy(product) }
                        } label: {
                            HStack {
                                Text(title(for: product))
                                Spacer()
                                Text(product.displayPrice).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(jar.state == .buying)
                    }
                }
            }
            switch jar.state {
            case .thanks:
                Section { Label(L("Danke! Das freut mich sehr."), systemImage: "heart.fill").foregroundStyle(.pink) }
            case .pending:
                Section { Text(L("Der Kauf wartet auf Freigabe.")).foregroundStyle(.secondary) }
            case .failed(let message):
                Section { Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
            default:
                EmptyView()
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 340)
        .navigationTitle(L("Nucleon unterstützen"))
        .task { await jar.load() }
    }
}
