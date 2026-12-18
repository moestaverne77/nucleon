import Foundation

/// Textfunktionen nach BBEdits Menü „Text“: sortieren, Duplikate entfernen, nummerieren, umbrechen, Tabs, Anführungszeichen.
enum TextTools {
    /// Zerlegt in Zeilen, wendet `transform` an und setzt wieder zusammen (Zeilenende und letzter Umbruch bleiben).
    private static func perLines(_ text: String, _ transform: ([String]) -> [String]) -> String {
        let crlf = text.contains("\r\n")
        let normalized = crlf ? text.replacingOccurrences(of: "\r\n", with: "\n") : text
        let trailing = normalized.hasSuffix("\n")
        var lines = normalized.components(separatedBy: "\n")
        if trailing { lines.removeLast() }
        var result = transform(lines).joined(separator: "\n")
        if trailing { result += "\n" }
        return crlf ? result.replacingOccurrences(of: "\n", with: "\r\n") : result
    }

    static func sortLines(_ text: String, descending: Bool = false) -> String {
        perLines(text) { lines in
            let sorted = lines.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            return descending ? sorted.reversed() : sorted
        }
    }

    /// Entfernt doppelte Zeilen (die erste bleibt, die Reihenfolge ebenfalls).
    static func uniqueLines(_ text: String) -> String {
        perLines(text) { lines in
            var seen = Set<String>()
            return lines.filter { seen.insert($0).inserted }
        }
    }

    static func reverseLines(_ text: String) -> String { perLines(text) { $0.reversed() } }

    static func removeBlankLines(_ text: String) -> String {
        perLines(text) { $0.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
    }

    static func numberLines(_ text: String) -> String {
        perLines(text) { lines in
            let width = String(lines.count).count
            return lines.enumerated().map { index, line in
                String(repeating: " ", count: width - String(index + 1).count) + "\(index + 1)  " + line
            }
        }
    }

    /// Bricht Absätze (durch Leerzeilen getrennt) bei `width` Zeichen um; die Einrückung der ersten Zeile bleibt.
    static func wrap(_ text: String, width: Int) -> String {
        perLines(text) { lines in
            var out: [String] = []
            var paragraph: [String] = []
            func flush() {
                guard let first = paragraph.first else { return }
                let indent = String(first.prefix { $0 == " " || $0 == "\t" })
                let words = paragraph.flatMap { $0.split(whereSeparator: { $0 == " " || $0 == "\t" }) }.map(String.init)
                var line = indent
                var empty = true
                for word in words {
                    if !empty && line.count + 1 + word.count > width {
                        out.append(line)
                        line = indent + word
                    } else {
                        line += (empty ? "" : " ") + word
                    }
                    empty = false
                }
                out.append(line)
                paragraph = []
            }
            for line in lines {
                if line.trimmingCharacters(in: .whitespaces).isEmpty { flush(); out.append(line) } else { paragraph.append(line) }
            }
            flush()
            return out
        }
    }

    /// Führende Tabulatoren in Leerzeichen (alle Tabs im Text).
    static func tabsToSpaces(_ text: String, tabLength: Int) -> String {
        text.replacingOccurrences(of: "\t", with: String(repeating: " ", count: max(1, tabLength)))
    }

    /// Führende Leerzeichen-Gruppen in Tabulatoren.
    static func leadingSpacesToTabs(_ text: String, tabLength: Int) -> String {
        let width = max(1, tabLength)
        return perLines(text) { lines in
            lines.map { line in
                let spaces = line.prefix { $0 == " " }.count
                let tabs = spaces / width
                return String(repeating: "\t", count: tabs) + String(repeating: " ", count: spaces % width) + line.dropFirst(spaces)
            }
        }
    }

    static func straightenQuotes(_ text: String) -> String {
        var result = text
        for q in ["“", "”", "„", "‟", "«", "»"] { result = result.replacingOccurrences(of: q, with: "\"") }
        for q in ["‘", "’", "‚", "‛"] { result = result.replacingOccurrences(of: q, with: "'") }
        return result
    }

    static func curlyQuotes(_ text: String, english: Bool) -> String {
        let doubleOpen = english ? "“" : "„", doubleClose = english ? "”" : "“"
        let singleOpen = english ? "‘" : "‚", singleClose = "’"
        var out = ""
        var previous: Character?
        for ch in text {
            let opening = previous == nil || previous!.isWhitespace || "([{—–-".contains(previous!)
            if ch == "\"" {
                out += opening ? doubleOpen : doubleClose
            } else if ch == "'" {
                let inWord = previous.map { $0.isLetter || $0.isNumber } ?? false
                out += inWord ? singleClose : (opening ? singleOpen : singleClose)
            } else {
                out.append(ch)
            }
            previous = ch
        }
        return out
    }

    static func titleCase(_ text: String) -> String { text.capitalized }
}

/// Zeilenweiser Vergleich zweier Texte (längste gemeinsame Teilfolge).
struct DiffLine: Identifiable {
    enum Kind { case same, added, removed }
    let id: Int
    let kind: Kind
    let text: String
    let oldNumber: Int?
    let newNumber: Int?
}

enum LineDiff {
    static func lines(_ text: String) -> [String] {
        var parts = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if parts.last == "" { parts.removeLast() }
        return parts
    }

    /// `nil`, wenn die Texte zu groß für den Vergleich sind.
    static func compute(old: [String], new: [String]) -> [DiffLine]? {
        var prefix = 0
        while prefix < old.count, prefix < new.count, old[prefix] == new[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < old.count - prefix, suffix < new.count - prefix,
              old[old.count - 1 - suffix] == new[new.count - 1 - suffix] { suffix += 1 }
        let a = Array(old[prefix..<(old.count - suffix)])
        let b = Array(new[prefix..<(new.count - suffix)])
        if a.count * b.count > 25_000_000 { return nil }

        var result: [DiffLine] = []
        func add(_ kind: DiffLine.Kind, _ text: String, _ o: Int?, _ n: Int?) {
            result.append(DiffLine(id: result.count, kind: kind, text: text, oldNumber: o, newNumber: n))
        }
        for k in 0..<prefix { add(.same, old[k], k + 1, k + 1) }

        let w = b.count + 1
        var table = [Int32](repeating: 0, count: (a.count + 1) * w)
        if !a.isEmpty && !b.isEmpty {
            for i in stride(from: a.count - 1, through: 0, by: -1) {
                for j in stride(from: b.count - 1, through: 0, by: -1) {
                    table[i * w + j] = a[i] == b[j] ? table[(i + 1) * w + j + 1] + 1 : max(table[(i + 1) * w + j], table[i * w + j + 1])
                }
            }
        }
        var i = 0, j = 0
        while i < a.count || j < b.count {
            if i < a.count, j < b.count, a[i] == b[j] {
                add(.same, a[i], prefix + i + 1, prefix + j + 1); i += 1; j += 1
            } else if j < b.count, i == a.count || table[i * w + j + 1] >= table[(i + 1) * w + j] {
                add(.added, b[j], nil, prefix + j + 1); j += 1
            } else {
                add(.removed, a[i], prefix + i + 1, nil); i += 1
            }
        }
        for k in 0..<suffix {
            add(.same, old[old.count - suffix + k], old.count - suffix + k + 1, new.count - suffix + k + 1)
        }
        return result
    }
}

struct DiffRequest: Identifiable {
    let id = UUID()
    let title: String
    let oldName: String
    let newName: String
    let old: String
    let new: String
}
