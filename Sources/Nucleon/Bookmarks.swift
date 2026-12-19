import Foundation

/// Merkt sich in der Sandbox den Zugriff auf Ordner und Dateien, die du gewählt hast („Security-scoped Bookmarks“).
/// Ohne Sandbox tut alles hier nichts.
///
/// Nach einem Neustart darf die Sandbox sonst nicht mehr auf zuletzt geöffnete Projekte zugreifen. Ein Bookmark auf einen
/// Ordner gilt für alles darin, deshalb reicht ein Eintrag je Projekt.
enum Bookmarks {
    private static let key = "securityScopedBookmarks"
    private static let limit = 100
    /// URLs, deren Zugriff gerade geöffnet ist. Sie bleiben bis zum Ende der App geöffnet.
    private static var active: [String: URL] = [:]

    private static var stored: [String: Data] {
        get { UserDefaults.standard.dictionary(forKey: key) as? [String: Data] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// Nach Öffnen-Dialog, Drop oder „Öffnen mit“: Bookmark anlegen.
    static func remember(_ url: URL) {
        guard Sandbox.isActive, url.isFileURL else { return }
        let path = url.standardizedFileURL.path
        guard let data = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        var all = stored
        all[path] = data
        if all.count > limit {
            // Älteste zuerst entfernen: ohne Datum einfach beliebige, aber nie den frisch angelegten.
            for extra in all.keys.filter({ $0 != path }).prefix(all.count - limit) { all[extra] = nil }
        }
        stored = all
        active[path] = url
    }

    /// Vor dem Lesen eines Pfads aus dem gesicherten Zustand: Zugriff wieder öffnen.
    /// Gilt auch für Dateien in einem gemerkten Ordner. Gibt `true` zurück, wenn der Pfad erreichbar sein sollte.
    @discardableResult
    static func restore(_ path: String) -> Bool {
        guard Sandbox.isActive else { return true }
        let path = (path as NSString).standardizingPath
        if covered(path) { return true }
        // Längster gemerkter Vorfahre (oder der Pfad selbst).
        let candidates = stored.keys.filter { path == $0 || path.hasPrefix($0 + "/") }.sorted { $0.count > $1.count }
        for candidate in candidates {
            guard let data = stored[candidate] else { continue }
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale),
                  url.startAccessingSecurityScopedResource() else { continue }
            active[candidate] = url
            if stale { remember(url) }
            return true
        }
        return false
    }

    private static func covered(_ path: String) -> Bool {
        active.keys.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
}
