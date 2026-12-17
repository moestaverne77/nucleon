import Foundation
import Observation

/// Ein geöffnetes Textdokument (ein Tab). `url == nil` bedeutet „unbenannt“.
@Observable
final class Document: Identifiable {
    let id = UUID()
    var url: URL?
    var text: String
    var isDirty = false

    var name: String { url?.lastPathComponent ?? "Unbenannt" }

    init(url: URL) throws {
        self.url = url
        self.text = try String(contentsOf: url, encoding: .utf8)
    }

    /// Leeres, noch nicht gespeichertes Dokument.
    init() {
        self.url = nil
        self.text = ""
    }
}
