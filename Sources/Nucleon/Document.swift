import AppKit
import Observation

extension Notification.Name {
    /// Wird gepostet, wenn sich die Git-Markierungen eines Dokuments geändert haben (Objekt = Document).
    static let gitMarksChanged = Notification.Name("NucleonGitMarksChanged")
}

/// Ein geöffnetes Textdokument. `url == nil` bedeutet „unbenannt“.
///
/// Der Text liegt in einem `NSTextStorage`, den sich mehrere Editoransichten teilen (Bereiche teilen).
/// Jede Datei lässt sich öffnen: erst UTF-8, dann UTF-16 (mit BOM), sonst Latin-1.
/// Latin-1 bildet alle 256 Byte-Werte verlustfrei ab, deshalb zerstört Speichern auch Binärdateien nicht.
@Observable
final class Document: Identifiable {
    enum GitMark { case added, modified, deleted }

    let id = UUID()
    var url: URL?
    var encoding: String.Encoding
    var isDirty = false
    /// Zählt Textänderungen, damit Inspektor und Statusleiste neu zeichnen.
    var revision = 0
    var lineEnding: String
    /// 1-basierte Zeilennummer → Markierung gegenüber `HEAD`.
    var gitMarks: [Int: GitMark] = [:]

    let storage: NSTextStorage

    @ObservationIgnored private var lineCache: (revision: Int, length: Int, count: Int)?
    /// Anzahl der Zeilen (für die Breite der Zeilennummern-Spalte). Wird je Textstand nur einmal gezählt.
    var lineCount: Int {
        _ = revision
        let ns = storage.string as NSString
        if let cache = lineCache, cache.revision == revision, cache.length == ns.length { return cache.count }
        var count = 1
        for i in 0..<ns.length where ns.character(at: i) == 10 { count += 1 }
        lineCache = (revision, ns.length, count)
        return count
    }

    /// Scrollposition und Auswahl je Bereich (Pane-ID), damit ein Tab-Wechsel, Teilen oder Verschieben
    /// die Ansicht nicht auf Zeile 1 zurücksetzt.
    struct ViewState { var scrollY: CGFloat; var selection: NSRange }
    @ObservationIgnored var viewStates: [UUID: ViewState] = [:]
    /// Änderungsdatum der Datei beim letzten Lesen oder Schreiben: erkennt Änderungen von außen.
    @ObservationIgnored var diskDate: Date?

    static func modificationDate(of url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    var text: String { _ = revision; return storage.string }
    var name: String { url?.lastPathComponent ?? L("Unbenannt") }

    var encodingName: String {
        switch encoding {
        case .utf8: return "UTF-8"
        case .utf16: return "UTF-16"
        case .isoLatin1: return "Latin-1 (Bytes)"
        case .macOSRoman: return "Mac Roman"
        case .windowsCP1252: return "Windows-1252"
        default: return L("Andere")
        }
    }

    static func name(of encoding: String.Encoding) -> String {
        switch encoding {
        case .utf8: return "UTF-8"
        case .utf16: return "UTF-16"
        case .isoLatin1: return "Latin-1"
        case .macOSRoman: return "Mac Roman"
        case .windowsCP1252: return "Windows-1252"
        default: return L("Andere")
        }
    }

    static func decode(_ data: Data) -> (String, String.Encoding) {
        if let s = String(data: data, encoding: .utf8) { return (s, .utf8) }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let s = String(data: data, encoding: .utf16) { return (s, .utf16) }
        // Atoms core.fileEncoding: bevorzugte Kodierung versuchen, bevor Latin-1 (verlustfrei) greift.
        let preferred = Prefs.defaultEncoding
        if preferred != .utf8, preferred != .utf16, preferred != .isoLatin1,
           let s = String(data: data, encoding: preferred) { return (s, preferred) }
        return (String(data: data, encoding: .isoLatin1) ?? "", .isoLatin1)
    }

    init(url: URL) throws {
        let (string, enc) = Document.decode(try Data(contentsOf: url))
        self.url = url
        self.encoding = enc
        self.storage = NSTextStorage(string: string)
        self.lineEnding = string.contains("\r\n") ? "CRLF" : "LF"
        self.diskDate = Document.modificationDate(of: url)
    }

    /// Leeres, noch nicht gespeichertes Dokument.
    init() {
        url = nil
        encoding = Prefs.defaultEncoding
        storage = NSTextStorage(string: "")
        lineEnding = "LF"
    }

    /// Manuell gewählte Sprache (Dateiendung als Schlüssel); `nil` = nach Dateiendung.
    var languageOverride: String?
    var syntaxExtension: String { languageOverride ?? (url?.pathExtension ?? "") }

    /// Wandelt alle Zeilenenden um („LF“ oder „CRLF“). Setzt Cursor und Undo-Verlauf der Ansicht zurück.
    func convertLineEndings(to target: String) {
        let unified = storage.string.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let result = target == "CRLF" ? unified.replacingOccurrences(of: "\n", with: "\r\n") : unified
        if result != storage.string {
            storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: result)
        }
        lineEnding = target
    }

    /// Optionales Aufräumen beim Speichern: Leerzeichen am Zeilenende entfernen, Zeilenumbruch am Dateiende.
    func applySaveCleanup(trimTrailing: Bool, finalNewline: Bool) {
        guard trimTrailing || finalNewline else { return }
        var changed = false
        storage.beginEditing()
        if trimTrailing, let regex = try? NSRegularExpression(pattern: #"[ \t]+(?=\r?$)"#, options: .anchorsMatchLines) {
            let ns = storage.string as NSString
            let isMarkdown = ["md", "markdown"].contains(syntaxExtension.lowercased())
            let keepMarkdown = isMarkdown && Prefs.bool("keepMarkdownLinebreakWhitespace")
            let skipBlank = Prefs.bool("ignoreWhitespaceOnlyLines")
            let matches = regex.matches(in: storage.string, range: NSRange(location: 0, length: storage.length))
            for match in matches.reversed() {          // von hinten, damit die Positionen stimmen
                let lineStart = ns.lineRange(for: NSRange(location: match.range.location, length: 0)).location
                let onlyWhitespace = lineStart == match.range.location
                if skipBlank && onlyWhitespace { continue }
                // Markdown: zwei Leerzeichen am Zeilenende sind ein harter Umbruch.
                if keepMarkdown && !onlyWhitespace && match.range.length >= 2
                    && ns.substring(with: match.range).allSatisfy({ $0 == " " }) { continue }
                storage.replaceCharacters(in: match.range, with: "")
                changed = true
            }
        }
        if finalNewline, storage.length > 0, !storage.string.hasSuffix("\n") {
            storage.replaceCharacters(in: NSRange(location: storage.length, length: 0), with: lineEnding == "CRLF" ? "\r\n" : "\n")
            changed = true
        }
        storage.endEditing()
        if changed { revision += 1 }
    }

    /// Lädt die Datei mit einer bestimmten Kodierung neu (BBEdit „Reopen Using Encoding“).
    func reload(encoding enc: String.Encoding) throws {
        guard let url else { return }
        let data = try Data(contentsOf: url)
        guard let string = String(data: data, encoding: enc) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        encoding = enc
        lineEnding = string.contains("\r\n") ? "CRLF" : "LF"
        storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: string)
        isDirty = false
        revision += 1
        diskDate = Document.modificationDate(of: url)
        Recovery.discard(self)
    }

    /// Lädt den Inhalt neu von der Platte (nach „Alle ersetzen“).
    func reloadFromDisk() throws {
        guard let url else { return }
        let (string, enc) = Document.decode(try Data(contentsOf: url))
        encoding = enc
        lineEnding = string.contains("\r\n") ? "CRLF" : "LF"
        storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: string)
        isDirty = false
        revision += 1
        diskDate = Document.modificationDate(of: url)
        Recovery.discard(self)
    }

    /// Cursorposition einer Ansicht für die Statusleiste des Bereichs.
    func cursorInfo(in textView: NSTextView) -> CursorInfo {
        let ranges = textView.selectedRanges.map(\.rangeValue)
        guard let first = ranges.first else { return CursorInfo() }
        let ns = textView.string as NSString
        let location = min(first.location, ns.length)
        var line = 1
        var lineStart = 0
        // Zeilen bis zum Cursor zählen (bei sehr großen Dateien nur grob, um das Tippen nicht zu bremsen).
        if ns.length <= 2_000_000 {
            while true {
                let lr = ns.lineRange(for: NSRange(location: lineStart, length: 0))
                if NSMaxRange(lr) <= location && NSMaxRange(lr) < ns.length { lineStart = NSMaxRange(lr); line += 1 } else { break }
            }
        }
        return CursorInfo(line: line, column: location - lineStart + 1,
                          selectionLength: ranges.reduce(0) { $0 + $1.length }, selectionCount: ranges.count)
    }
}

struct CursorInfo: Equatable {
    var line = 1
    var column = 1
    var selectionLength = 0
    var selectionCount = 1
}
