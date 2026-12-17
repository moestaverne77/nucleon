import Foundation

/// Knoten des Dateibaums. `children == nil` bedeutet Datei (kein Disclosure-Pfeil).
struct FileNode: Identifiable, Hashable {
    let url: URL
    var children: [FileNode]?
    var id: URL { url }
    var name: String { url.lastPathComponent }
    var isDirectory: Bool { children != nil }

    private static let ignored: Set<String> = [".git", "node_modules", ".build", "DerivedData", ".DS_Store"]

    static func scan(_ dir: URL, depth: Int = 0, maxDepth: Int = 8) -> [FileNode] {
        guard depth <= maxDepth,
              let items = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
              ) else { return [] }

        return items
            .filter { !ignored.contains($0.lastPathComponent) }
            .map { url -> FileNode in
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                return FileNode(url: url, children: isDir ? scan(url, depth: depth + 1, maxDepth: maxDepth) : nil)
            }
            .sorted {
                if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    /// Alle Dateien (flach) für den Fuzzy-Finder.
    var allFiles: [URL] {
        guard let children else { return [url] }
        return children.flatMap(\.allFiles)
    }
}
