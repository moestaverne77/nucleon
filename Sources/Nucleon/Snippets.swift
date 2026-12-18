import AppKit

/// Snippets nach Atoms Syntax (`$1`, `${1:Vorgabe}`, `$0`, verschachtelt, `\\`/`\$`/`\}` als Escape).
/// Quellen: die Atom-Sprachpakete (`SnippetData`), eigene Dateien in `~/.nucleon/snippets.json`.
struct Snippet {
    let name: String
    let prefix: String
    let body: String
}

enum SnippetLibrary {
    private static let scopes: [String: [String]] = [
        "js": [".source.js"], "jsx": [".source.js"], "mjs": [".source.js"], "cjs": [".source.js"],
        "ts": [".source.js"], "tsx": [".source.js"],
        "py": [".source.python"], "go": [".source.go"], "rb": [".source.ruby"],
        "sh": [".source.shell"], "bash": [".source.shell"], "zsh": [".source.shell"],
        "css": [".source.css"], "c": [".source.c"], "h": [".source.c"],
        "cpp": [".source.cpp"], "cc": [".source.cpp"], "hpp": [".source.cpp"], "m": [".source.objc"], "mm": [".source.objcpp"],
    ]

    private static let swift: [Snippet] = [
        Snippet(name: "func", prefix: "func", body: "func ${1:name}(${2:arguments}) ${3:-> ${4:Type} }{\n\t$0\n}"),
        Snippet(name: "if", prefix: "if", body: "if ${1:condition} {\n\t$0\n}"),
        Snippet(name: "if let", prefix: "iflet", body: "if let ${1:value} = ${2:optional} {\n\t$0\n}"),
        Snippet(name: "guard", prefix: "guard", body: "guard ${1:condition} else {\n\t${2:return}\n}"),
        Snippet(name: "for in", prefix: "for", body: "for ${1:item} in ${2:items} {\n\t$0\n}"),
        Snippet(name: "switch", prefix: "switch", body: "switch ${1:value} {\ncase ${2:pattern}:\n\t$0\ndefault:\n\tbreak\n}"),
        Snippet(name: "struct", prefix: "struct", body: "struct ${1:Name} {\n\t$0\n}"),
        Snippet(name: "class", prefix: "class", body: "final class ${1:Name} {\n\t$0\n}"),
        Snippet(name: "enum", prefix: "enum", body: "enum ${1:Name} {\n\tcase ${2:value}\n}"),
        Snippet(name: "extension", prefix: "ext", body: "extension ${1:Type} {\n\t$0\n}"),
    ]

    static var userFile: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".nucleon/snippets.json") }

    private static func user(for ext: String) -> [Snippet] {
        guard let data = try? Data(contentsOf: userFile),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        var list: [Snippet] = []
        for key in [ext, "*"] {
            for item in (json[key] as? [[String: String]]) ?? [] {
                if let prefix = item["prefix"], let body = item["body"] {
                    list.append(Snippet(name: item["name"] ?? prefix, prefix: prefix, body: body))
                }
            }
        }
        return list
    }

    /// Snippets für eine Dateiendung; eigene stehen vorn und überschreiben gleiche Kürzel.
    static func snippets(forExtension ext: String) -> [Snippet] {
        let ext = ext.lowercased()
        var list = user(for: ext)
        if ext == "swift" { list += swift }
        for scope in scopes[ext] ?? [] {
            for entry in SnippetData.atom[scope] ?? [] where entry.count == 3 {
                list.append(Snippet(name: entry[0], prefix: entry[1], body: entry[2]))
            }
        }
        return list
    }

    /// Legt die Datei für eigene Snippets an (falls nötig) und gibt ihre URL zurück.
    static func ensureUserFile() -> URL {
        let url = userFile
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let template = """
            {
              "*": [
                { "name": "Datum-Platzhalter", "prefix": "todo", "body": "// TODO: ${1:was noch fehlt}" }
              ],
              "js": [
                { "name": "console.log", "prefix": "cl", "body": "console.log(${1:value});$0" }
              ]
            }

            """
            try? template.write(to: url, atomically: true, encoding: .utf8)
        }
        return url
    }
}

/// Zerlegter Snippet-Text: fertiger Text plus Platzhalter (Nummer, Ort, Länge in UTF-16).
struct ParsedSnippet {
    var text = ""
    var stops: [(index: Int, location: Int, length: Int)] = []
}

enum SnippetParser {
    static func parse(_ body: String, indent: String, unit: String, selection: String = "") -> ParsedSnippet {
        var result = ParsedSnippet()
        let chars = Array(body)
        var pos = 0

        func emit(_ s: String) { result.text += s }
        func length() -> Int { result.text.utf16.count }

        func parseSequence(untilBrace: Bool) {
            while pos < chars.count {
                let c = chars[pos]
                if c == "}" && untilBrace { return }
                if c == "\\", pos + 1 < chars.count, "\\$}".contains(chars[pos + 1]) {
                    emit(String(chars[pos + 1])); pos += 2; continue
                }
                if c == "\n" { emit("\n" + indent); pos += 1; continue }
                if c == "\t" { emit(unit); pos += 1; continue }
                if c == "$" {
                    // $SELECTION / $TM_SELECTED_TEXT: der markierte Text (BBEdit „#SELECTION#“).
                    var matchedVariable = false
                    for name in ["TM_SELECTED_TEXT", "SELECTION"] {
                        let end = pos + 1 + name.count
                        if end <= chars.count, String(chars[(pos + 1)..<end]) == name {
                            emit(selection); pos = end; matchedVariable = true
                            break
                        }
                    }
                    if matchedVariable { continue }
                    // $1  oder  ${1}  oder  ${1:Vorgabe}
                    if pos + 1 < chars.count, chars[pos + 1].isNumber {
                        var j = pos + 1; var number = ""
                        while j < chars.count, chars[j].isNumber { number.append(chars[j]); j += 1 }
                        result.stops.append((Int(number) ?? 0, length(), 0))
                        pos = j; continue
                    }
                    if pos + 1 < chars.count, chars[pos + 1] == "{" {
                        var j = pos + 2; var number = ""
                        while j < chars.count, chars[j].isNumber { number.append(chars[j]); j += 1 }
                        if !number.isEmpty, j < chars.count {
                            if chars[j] == "}" { result.stops.append((Int(number) ?? 0, length(), 0)); pos = j + 1; continue }
                            if chars[j] == ":" {
                                let start = length()
                                pos = j + 1
                                parseSequence(untilBrace: true)
                                if pos < chars.count { pos += 1 }          // schließende }
                                result.stops.append((Int(number) ?? 0, start, length() - start))
                                continue
                            }
                        }
                    }
                }
                emit(String(c)); pos += 1
            }
        }
        parseSequence(untilBrace: false)
        return result
    }
}

/// Eine laufende Snippet-Sitzung: Tab springt durch die Platzhalter, `$0` beendet sie.
final class SnippetSession {
    private var groups: [(index: Int, ranges: [NSRange])]
    private var current = 0
    private var lastLength: Int
    weak var textView: NSTextView?

    init(parsed: ParsedSnippet, origin: Int, textView: NSTextView) {
        var byIndex: [Int: [NSRange]] = [:]
        for stop in parsed.stops { byIndex[stop.index, default: []].append(NSRange(location: origin + stop.location, length: stop.length)) }
        // Reihenfolge 1, 2, 3 … und zuletzt $0 (oder das Ende des Snippets).
        var indices = byIndex.keys.filter { $0 != 0 }.sorted()
        indices.append(0)
        if byIndex[0] == nil { byIndex[0] = [NSRange(location: origin + parsed.text.utf16.count, length: 0)] }
        groups = indices.map { ($0, (byIndex[$0] ?? []).sorted { $0.location < $1.location }) }
        current = -1
        lastLength = textView.textStorage?.length ?? 0
        self.textView = textView
    }

    /// Springt zum nächsten Platzhalter. Gibt `false` zurück, wenn die Sitzung zu Ende ist.
    @discardableResult
    func advance() -> Bool {
        guard let tv = textView, let storage = tv.textStorage else { return false }
        if current >= 0 { sync(storage) }
        lastLength = storage.length
        current += 1
        guard current < groups.count else { return false }
        let ranges = groups[current].ranges
        guard let first = ranges.first else { return advance() }
        tv.setSelectedRange(NSRange(location: min(first.location, storage.length),
                                    length: min(first.length, max(0, storage.length - first.location))))
        tv.scrollRangeToVisible(tv.selectedRange())
        return current < groups.count - 1
    }

    /// Nach dem Tippen im aktuellen Platzhalter: Positionen nachziehen und Spiegel-Platzhalter angleichen.
    private func sync(_ storage: NSTextStorage) {
        let g = current
        guard !groups[g].ranges.isEmpty else { return }
        adjust(group: g, rangeIndex: 0, delta: storage.length - lastLength)
        let active = groups[g].ranges[0]
        guard NSMaxRange(active) <= storage.length else { return }
        let text = (storage.string as NSString).substring(with: active)
        // Spiegel (gleiche Nummer an anderen Stellen) von hinten nach vorn ersetzen.
        let order = groups[g].ranges.indices.dropFirst().sorted { groups[g].ranges[$0].location > groups[g].ranges[$1].location }
        for r in order {
            let mirror = groups[g].ranges[r]
            guard NSMaxRange(mirror) <= storage.length else { continue }
            storage.replaceCharacters(in: mirror, with: text)
            adjust(group: g, rangeIndex: r, delta: text.utf16.count - mirror.length)
        }
    }

    /// Ein Platzhalter ändert seine Länge um `delta`; alles dahinter rückt mit.
    private func adjust(group: Int, rangeIndex: Int, delta: Int) {
        guard delta != 0 else { return }
        let location = groups[group].ranges[rangeIndex].location
        for g in groups.indices {
            for r in groups[g].ranges.indices {
                if g == group && r == rangeIndex {
                    groups[g].ranges[r].length = max(0, groups[g].ranges[r].length + delta)
                } else if groups[g].ranges[r].location > location {
                    groups[g].ranges[r].location += delta
                }
            }
        }
    }
}
