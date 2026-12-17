import AppKit
import SwiftTreeSitter
import TreeSitterBash
import TreeSitterC
import TreeSitterCSS
import TreeSitterGo
import TreeSitterHTML
import TreeSitterJava
import TreeSitterJavaScript
import TreeSitterJSON
import TreeSitterPython
import TreeSitterRust
import TreeSitterSwift
import TreeSitterTOML
import TreeSitterTypeScript
import TreeSitterYAML

/// Syntaxfärbung über Tree-sitter: der Text wird zu einem echten Syntaxbaum geparst und mit der
/// `highlights.scm` der jeweiligen Grammatik eingefärbt. Unbekannte Sprachen bleiben beim Regex-Färber.
final class TreeSitterHighlighter {
    private struct Spec {
        let query: String
        let language: () -> OpaquePointer
    }

    private static let specs: [String: Spec] = {
        var m: [String: Spec] = [:]
        func add(_ exts: [String], _ query: String, _ lang: @escaping () -> OpaquePointer) {
            for e in exts { m[e] = Spec(query: query, language: lang) }
        }
        add(["js", "mjs", "cjs"], GrammarQueries.javascript) { tree_sitter_javascript() }
        add(["jsx"], GrammarQueries.jsx) { tree_sitter_javascript() }
        add(["ts", "mts", "cts"], GrammarQueries.typescript) { tree_sitter_typescript() }
        add(["tsx"], GrammarQueries.tsx) { tree_sitter_tsx() }
        add(["py", "pyw"], GrammarQueries.python) { tree_sitter_python() }
        add(["json", "jsonc", "geojson"], GrammarQueries.json) { tree_sitter_json() }
        add(["css"], GrammarQueries.css) { tree_sitter_css() }
        add(["html", "htm"], GrammarQueries.html) { tree_sitter_html() }
        add(["sh", "bash", "zsh"], GrammarQueries.bash) { tree_sitter_bash() }
        add(["go"], GrammarQueries.go) { tree_sitter_go() }
        add(["rs"], GrammarQueries.rust) { tree_sitter_rust() }
        add(["java"], GrammarQueries.java) { tree_sitter_java() }
        add(["c", "h"], GrammarQueries.c) { tree_sitter_c() }
        add(["yml", "yaml"], GrammarQueries.yaml) { tree_sitter_yaml() }
        add(["toml"], GrammarQueries.toml) { tree_sitter_toml() }
        add(["swift"], GrammarQueries.swift) { tree_sitter_swift() }
        return m
    }()

    static func supports(extension ext: String) -> Bool { specs[ext.lowercased()] != nil }

    /// Größer als das hier wird nicht geparst (das Ganze läuft bei jeder Änderung neu).
    static let sizeLimit = 1_500_000

    private let parser = Parser()
    private let query: Query

    init?(forExtension ext: String) {
        guard let spec = Self.specs[ext.lowercased()] else { return nil }
        let language = Language(language: spec.language())
        do {
            try parser.setLanguage(language)
            query = try Query(language: language, data: Data(spec.query.utf8))
        } catch {
            return nil
        }
    }

    /// Färbt den ganzen Text ein. Gibt `false` zurück, wenn nicht geparst werden konnte (dann greift der Regex-Färber).
    @discardableResult
    func apply(to textView: NSTextView) -> Bool {
        guard let layout = textView.layoutManager else { return false }
        let text = textView.string
        let length = (text as NSString).length
        guard length <= Self.sizeLimit, let tree = parser.parse(text) else { return false }

        let full = NSRange(location: 0, length: length)
        layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: full)

        let highlights = query.execute(in: tree)
            .resolve(with: .init(string: text))
            .highlights()
        for item in highlights {
            guard let kind = Self.kind(for: item.nameComponents),
                  item.range.location >= 0, NSMaxRange(item.range) <= length else { continue }
            layout.addTemporaryAttribute(.foregroundColor, value: kind.color, forCharacterRange: item.range)
        }
        return true
    }

    /// Zuordnung der Capture-Namen (`@keyword.control`, `@string.special.key` …) zu unseren Farben.
    /// Spezifischere Treffer kommen später und überschreiben allgemeinere.
    static func kind(for name: [String]) -> TokenKind? {
        guard let first = name.first else { return nil }
        let joined = name.joined(separator: ".")
        switch joined {
        case "string.special.key", "string.special.symbol": return .property
        case "variable.builtin", "variable.parameter.builtin": return .constant
        case "function.builtin", "function.call", "function.method", "function.macro": return .function
        default: break
        }
        switch first {
        case "comment": return .comment
        case "string", "escape", "character": return .string
        case "number", "float": return .number
        case "constant", "boolean": return .constant
        case "keyword", "conditional", "repeat", "include", "exception", "storageclass", "preproc", "define": return .keyword
        case "type", "constructor", "module", "namespace", "tag", "class", "label": return .type
        case "function", "method": return .function
        case "property", "field", "attribute", "parameter": return .property
        case "embedded", "text": return nil
        default: return nil
        }
    }
}
