import Foundation
import AppKit

/// Einstellungen nach Atoms `config-schema` und den mitgelieferten Paketen (whitespace, bracket-matcher,
/// wrap-guide, tree-view, status-bar, autosave). Namen und Vorgaben entsprechen Atom, soweit es auf dem Mac Sinn ergibt.
enum Prefs {
    /// Atoms `core.ignoredNames` (dazu Build-Ordner, die Atom über .gitignore ausblendet).
    static let defaultIgnoredNames = ".git, .hg, .svn, .DS_Store, ._*, Thumbs.db, desktop.ini, CVS, node_modules, .build, DerivedData"

    static let defaults: [String: Any] = [
        // editor.*
        "editorFontFamily": "",                 // leer = Systemschrift (monospaced)
        "editorFontSize": 14.0,
        "editorLineHeight": 1.5,
        "editorTabLength": 2,
        "editorTabType": "auto",                // auto | soft | hard
        "editorSoftTabs": true,
        "editorWrapLines": true,                // editor.softWrap (hier standardmäßig an)
        "editorWrapAtPreferred": false,         // editor.softWrapAtPreferredLineLength
        "editorPreferredLineLength": 80,
        "editorShowInvisibles": false,
        "editorAutoIndent": true,
        "showLineNumbers": true,
        // wrap-guide
        "wrapGuideColumn": 80,                  // 0 = aus
        // whitespace
        "trimTrailingWhitespace": true,
        "ensureFinalNewline": true,
        "keepMarkdownLinebreakWhitespace": true,
        "ignoreWhitespaceOnlyLines": false,
        // bracket-matcher
        "matchBrackets": true,
        "autocompleteBrackets": true,
        "autocompleteSmartQuotes": true,
        "wrapSelectionsInBrackets": true,
        // autocomplete-plus: Wörter aus dem Dokument beim Tippen vorschlagen
        "autoSuggest": true,
        // autosave, status-bar, tree-view, core
        "autosave": false,
        "cursorPositionFormat": "%L:%C",
        "ignoredNames": defaultIgnoredNames,
        "sortFoldersBeforeFiles": true,
        "reopenProjectMenuCount": 15,
        "fileEncoding": "utf8",
        "showGitMarks": true,
        "spellCheck": false,
        "appLanguage": "system",
        "colorTheme": "system",
    ]

    static func register() { UserDefaults.standard.register(defaults: defaults) }

    static func bool(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }
    static func int(_ key: String) -> Int { UserDefaults.standard.integer(forKey: key) }
    static func string(_ key: String) -> String { UserDefaults.standard.string(forKey: key) ?? "" }
    static func double(_ key: String) -> Double { UserDefaults.standard.double(forKey: key) }

    static var tabLength: Int { max(1, int("editorTabLength")) }

    /// Weich (Leerzeichen) oder hart (Tabulator): bei „auto“ nach der ersten eingerückten Zeile im Text.
    static func usesSoftTabs(in text: String) -> Bool {
        switch string("editorTabType") {
        case "soft": return true
        case "hard": return false
        default:
            var seen = 0
            for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
                seen += 1
                if seen > 400 { break }
                if line.hasPrefix("\t") { return false }
                if line.hasPrefix(" "), line.drop(while: { $0 == " " }).first.map({ $0 != "*" }) ?? false { return true }
            }
            return bool("editorSoftTabs")
        }
    }

    static func font(size: CGFloat) -> NSFont {
        let family = string("editorFontFamily").trimmingCharacters(in: .whitespaces)
        if !family.isEmpty {
            if let font = NSFont(name: family, size: size) { return font }
            if let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size) { return font }
        }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    static var ignoredPatterns: [String] {
        string("ignoredNames").split(whereSeparator: { $0 == "," || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    static func isIgnored(_ name: String, patterns: [String]) -> Bool {
        patterns.contains { fnmatch($0, name, 0) == 0 }
    }

    static var defaultEncoding: String.Encoding {
        switch string("fileEncoding") {
        case "utf16": return .utf16
        case "latin1": return .isoLatin1
        case "macroman": return .macOSRoman
        case "windows1252": return .windowsCP1252
        default: return .utf8
        }
    }

    /// `%L` und `%C` ersetzen wie in Atoms Statusleiste.
    static func formatPosition(line: Int, column: Int) -> String {
        string("cursorPositionFormat").replacingOccurrences(of: "%L", with: "\(line)").replacingOccurrences(of: "%C", with: "\(column)")
    }
}
