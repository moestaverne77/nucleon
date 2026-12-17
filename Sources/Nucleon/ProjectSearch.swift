import Foundation

struct SearchOptions: Equatable {
    var query = ""
    var caseSensitive = false
    var regex = false
    var wholeWord = false
}

struct SearchMatch: Identifiable {
    let id = UUID()
    let url: URL
    let line: Int
    let text: String
}

/// Bricht eine laufende Suche ab (wird aus einem anderen Thread gesetzt).
final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    var value: Bool {
        get { lock.lock(); defer { lock.unlock() }; return cancelled }
        set { lock.lock(); cancelled = newValue; lock.unlock() }
    }
}

enum ProjectSearch {
    static let maxFileSize = 2_000_000
    static let maxMatches = 2_000

    static func makeRegex(_ options: SearchOptions) -> NSRegularExpression? {
        guard !options.query.isEmpty else { return nil }
        var pattern = options.regex ? options.query : NSRegularExpression.escapedPattern(for: options.query)
        if options.wholeWord { pattern = "\\b(?:" + pattern + ")\\b" }
        return try? NSRegularExpression(pattern: pattern, options: options.caseSensitive ? [] : [.caseInsensitive])
    }

    /// Liest eine Datei als UTF-8-Text; Binärdateien und große Dateien werden übersprungen.
    private static func readText(_ url: URL) -> String? {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= maxFileSize, let data = try? Data(contentsOf: url) else { return nil }
        if data.prefix(8000).contains(0) { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func search(files: [URL], options: SearchOptions, isCancelled: () -> Bool) -> [SearchMatch] {
        guard let regex = makeRegex(options) else { return [] }
        var results: [SearchMatch] = []

        for url in files {
            if isCancelled() || results.count >= maxMatches { break }
            guard let content = readText(url) else { continue }
            let ns = content as NSString
            var line = 1
            var cursor = 0

            regex.enumerateMatches(in: content, options: [], range: NSRange(location: 0, length: ns.length)) { match, _, stop in
                guard let range = match?.range, range.length > 0 else { return }
                while true {
                    let lr = ns.lineRange(for: NSRange(location: cursor, length: 0))
                    if NSMaxRange(lr) <= range.location && NSMaxRange(lr) < ns.length {
                        cursor = NSMaxRange(lr)
                        line += 1
                    } else { break }
                }
                var text = ns.substring(with: ns.lineRange(for: NSRange(location: cursor, length: 0)))
                    .trimmingCharacters(in: .newlines)
                if text.count > 300 { text = String(text.prefix(300)) + "…" }
                results.append(SearchMatch(url: url, line: line, text: text.trimmingCharacters(in: .whitespaces)))
                if results.count >= maxMatches || isCancelled() { stop.pointee = true }
            }
        }
        return results
    }

    /// Ersetzt in allen Dateien. Dateien in `skipping` (ungesicherte offene Dokumente) bleiben unberührt.
    static func replaceAll(files: [URL], options: SearchOptions, replacement: String,
                           skipping: Set<URL>) -> (changed: [URL], count: Int, skipped: Int) {
        guard let regex = makeRegex(options) else { return ([], 0, 0) }
        let template = options.regex ? replacement : NSRegularExpression.escapedTemplate(for: replacement)
        var changed: [URL] = []
        var count = 0
        var skipped = 0

        for url in files {
            guard let content = readText(url) else { continue }
            let range = NSRange(location: 0, length: (content as NSString).length)
            let n = regex.numberOfMatches(in: content, options: [], range: range)
            guard n > 0 else { continue }
            if skipping.contains(url) { skipped += 1; continue }
            let result = regex.stringByReplacingMatches(in: content, options: [], range: range, withTemplate: template)
            do {
                try result.write(to: url, atomically: true, encoding: .utf8)
                changed.append(url)
                count += n
            } catch { skipped += 1 }
        }
        return (changed, count, skipped)
    }
}
