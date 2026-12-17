import Foundation
import Observation

/// Ein geöffnetes Textdokument (ein Tab).
@Observable
final class Document: Identifiable {
    let id = UUID()
    let url: URL
    var text: String
    var isDirty = false

    var name: String { url.lastPathComponent }

    init(url: URL) throws {
        self.url = url
        self.text = try String(contentsOf: url, encoding: .utf8)
    }

    func save() throws {
        try text.write(to: url, atomically: true, encoding: .utf8)
        isDirty = false
    }
}
