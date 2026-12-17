import Foundation
import Observation

/// Ein geöffnetes Textdokument (ein Tab). `url == nil` bedeutet „unbenannt“.
///
/// Jede Datei lässt sich öffnen: erst UTF-8, dann UTF-16 (mit BOM), sonst Latin-1.
/// Latin-1 bildet alle 256 Byte-Werte verlustfrei ab, deshalb zerstört Speichern auch Binärdateien nicht.
@Observable
final class Document: Identifiable {
    let id = UUID()
    var url: URL?
    var text: String
    var encoding: String.Encoding
    var isDirty = false

    var name: String { url?.lastPathComponent ?? "Unbenannt" }

    var encodingName: String {
        switch encoding {
        case .utf8: return "UTF-8"
        case .utf16: return "UTF-16"
        case .isoLatin1: return "Latin-1 (Bytes)"
        default: return "Andere"
        }
    }

    init(url: URL) throws {
        let data = try Data(contentsOf: url)
        self.url = url
        if let s = String(data: data, encoding: .utf8) {
            text = s; encoding = .utf8
        } else if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
                  let s = String(data: data, encoding: .utf16) {
            text = s; encoding = .utf16
        } else {
            text = String(data: data, encoding: .isoLatin1) ?? ""
            encoding = .isoLatin1
        }
    }

    /// Leeres, noch nicht gespeichertes Dokument.
    init() {
        url = nil
        text = ""
        encoding = .utf8
    }
}
