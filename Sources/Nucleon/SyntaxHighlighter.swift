import AppKit

/// Regelbasiertes Syntax-Highlighting über temporäre Attribute des Layout-Managers.
/// Der Text selbst bleibt unverändert; Farben sind semantische Systemfarben und passen sich Hell/Dunkel an.
enum TokenKind {
    case keyword, type, string, number, comment

    var color: NSColor {
        switch self {
        case .keyword: return .systemPink
        case .type:    return .systemPurple
        case .string:  return .systemRed
        case .number:  return .systemBlue
        case .comment: return .secondaryLabelColor
        }
    }
}

struct SyntaxRule {
    let regex: NSRegularExpression
    let kind: TokenKind
}

struct LanguageSyntax {
    var keywords: [String] = []
    var highlightsTypes = true
    var lineComment: String? = nil          // regex-fertig, z. B. "//" oder "#"
    var blockComment = false                // /* … */
    var tripleQuotes = false                // Python
    var singleQuotes = true
    var backticks = false
    var hashComment: Bool { lineComment == "#" }
}

enum SyntaxHighlighter {
    private static let cLike = ["if","else","for","while","do","switch","case","default","break","continue","return",
        "func","function","fn","class","struct","enum","interface","protocol","extension","impl","trait","type",
        "var","let","const","static","public","private","protected","internal","final","override","abstract",
        "import","from","export","package","use","mod","as","in","is","new","this","self","super","nil","null",
        "true","false","try","catch","throw","throws","finally","async","await","guard","where","some","any","void","int","bool"]

    static func syntax(forExtension ext: String) -> LanguageSyntax? {
        switch ext.lowercased() {
        case "swift":
            return LanguageSyntax(keywords: cLike, lineComment: "//", blockComment: true, singleQuotes: false)
        case "js", "jsx", "mjs", "cjs", "ts", "tsx":
            return LanguageSyntax(keywords: cLike + ["undefined","typeof","instanceof","of","yield","delete","with","debugger"],
                                  lineComment: "//", blockComment: true, backticks: true)
        case "java", "kt", "c", "h", "cpp", "hpp", "cc", "m", "mm", "cs", "go", "dart":
            return LanguageSyntax(keywords: cLike, lineComment: "//", blockComment: true)
        case "rs":
            return LanguageSyntax(keywords: cLike + ["mut","pub","match","loop","move","ref","unsafe","crate","dyn"],
                                  lineComment: "//", blockComment: true, singleQuotes: false)
        case "py":
            return LanguageSyntax(keywords: ["def","class","if","elif","else","for","while","return","import","from","as","with",
                                             "try","except","finally","raise","pass","break","continue","lambda","yield","in","is",
                                             "not","and","or","None","True","False","async","await","global","nonlocal","del","assert"],
                                  lineComment: "#", tripleQuotes: true)
        case "rb":
            return LanguageSyntax(keywords: ["def","end","class","module","if","elsif","else","unless","while","until","for","do",
                                             "return","yield","begin","rescue","ensure","require","nil","true","false","self","and","or","not"],
                                  lineComment: "#")
        case "sh", "bash", "zsh":
            return LanguageSyntax(keywords: ["if","then","else","elif","fi","for","while","do","done","case","esac","in","function",
                                             "return","export","local","echo","exit"],
                                  highlightsTypes: false, lineComment: "#")
        case "yml", "yaml", "toml":
            return LanguageSyntax(keywords: ["true","false","null","yes","no"], highlightsTypes: false, lineComment: "#")
        case "json":
            return LanguageSyntax(keywords: ["true","false","null"], highlightsTypes: false, singleQuotes: false)
        case "css", "less", "scss":
            return LanguageSyntax(keywords: [], highlightsTypes: false, blockComment: true)
        default:
            return nil
        }
    }

    static func languageName(forExtension ext: String) -> String {
        let names = [
            "swift": "Swift", "js": "JavaScript", "jsx": "JavaScript (JSX)", "mjs": "JavaScript", "cjs": "JavaScript",
            "ts": "TypeScript", "tsx": "TypeScript (TSX)", "java": "Java", "kt": "Kotlin", "c": "C", "h": "C/C++-Header",
            "cpp": "C++", "hpp": "C++", "cc": "C++", "m": "Objective-C", "mm": "Objective-C++", "cs": "C#", "go": "Go",
            "dart": "Dart", "rs": "Rust", "py": "Python", "rb": "Ruby", "sh": "Shell", "bash": "Shell", "zsh": "Shell",
            "yml": "YAML", "yaml": "YAML", "toml": "TOML", "json": "JSON", "css": "CSS", "less": "Less", "scss": "SCSS",
            "md": "Markdown", "html": "HTML", "xml": "XML", "txt": "Klartext",
        ]
        return names[ext.lowercased()] ?? "Klartext"
    }

    static func rules(for syntax: LanguageSyntax) -> [SyntaxRule] {
        func make(_ pattern: String, _ kind: TokenKind, _ options: NSRegularExpression.Options = []) -> SyntaxRule? {
            (try? NSRegularExpression(pattern: pattern, options: options)).map { SyntaxRule(regex: $0, kind: kind) }
        }
        var rules: [SyntaxRule?] = []

        // Reihenfolge = Priorität: spätere Regeln überschreiben frühere.
        if syntax.highlightsTypes { rules.append(make(#"\b[A-Z][A-Za-z0-9_]*\b"#, .type)) }
        if !syntax.keywords.isEmpty {
            rules.append(make(#"\b(?:"# + syntax.keywords.joined(separator: "|") + #")\b"#, .keyword))
        }
        rules.append(make(#"\b(?:0x[0-9A-Fa-f]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"#, .number))
        rules.append(make(#""(?:\\.|[^"\\\n])*""#, .string))
        if syntax.singleQuotes { rules.append(make(#"'(?:\\.|[^'\\\n])*'"#, .string)) }
        if syntax.backticks { rules.append(make(#"`(?:\\.|[^`\\])*`"#, .string)) }
        if syntax.tripleQuotes {
            rules.append(make(#"\"\"\"[\s\S]*?\"\"\""#, .string))
            rules.append(make(#"'''[\s\S]*?'''"#, .string))
        }
        if let line = syntax.lineComment {
            rules.append(make(NSRegularExpression.escapedPattern(for: line) + #".*"#, .comment))
        }
        if syntax.blockComment { rules.append(make(#"/\*[\s\S]*?\*/"#, .comment)) }
        return rules.compactMap { $0 }
    }

    /// Maximale Dateigröße, ab der nicht mehr hervorgehoben wird (Zeichen).
    static let sizeLimit = 400_000

    static func apply(_ rules: [SyntaxRule], to textView: NSTextView) {
        guard let layout = textView.layoutManager else { return }
        let text = textView.string as NSString
        let full = NSRange(location: 0, length: text.length)

        layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: full)
        guard !rules.isEmpty, text.length <= sizeLimit else { return }

        for rule in rules {
            rule.regex.enumerateMatches(in: textView.string, options: [], range: full) { match, _, _ in
                guard let range = match?.range else { return }
                layout.addTemporaryAttribute(.foregroundColor, value: rule.kind.color, forCharacterRange: range)
            }
        }
    }
}
