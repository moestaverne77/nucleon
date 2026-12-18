import Foundation

/// Wiederherstellung nach einem Absturz: ungesicherter Text landet kurz nach jeder Änderung in
/// `~/Library/Application Support/Nucleon/Recovery`. Normales Sichern, Schließen mit „Nicht sichern“ und Beenden räumen auf.
enum Recovery {
    struct Entry: Codable {
        let id: String
        let path: String?
        let text: String
    }

    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Nucleon/Recovery", isDirectory: true)
    }

    private static var timers: [UUID: DispatchWorkItem] = [:]
    /// Wird nur vom ersten Fenster nach dem Start angeboten.
    static var offered = false

    private static func file(_ id: String) -> URL { directory.appendingPathComponent(id + ".json") }

    /// Schreibt den Text des Dokuments verzögert (1,5 s nach der letzten Änderung).
    static func schedule(_ doc: Document) {
        timers[doc.id]?.cancel()
        let work = DispatchWorkItem { [weak doc] in
            guard let doc, doc.isDirty else { return }
            store(doc)
        }
        timers[doc.id] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    static func store(_ doc: Document) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let entry = Entry(id: doc.id.uuidString, path: doc.url?.path, text: doc.text)
        if let data = try? JSONEncoder().encode(entry) { try? data.write(to: file(entry.id), options: .atomic) }
    }

    static func discard(_ doc: Document) {
        timers[doc.id]?.cancel()
        timers[doc.id] = nil
        try? FileManager.default.removeItem(at: file(doc.id.uuidString))
    }

    static func discardAll() {
        timers.values.forEach { $0.cancel() }
        timers = [:]
        try? FileManager.default.removeItem(at: directory)
    }

    static func pending() -> [Entry] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { try? Data(contentsOf: $0) }
            .compactMap { try? JSONDecoder().decode(Entry.self, from: $0) }
            .filter { !$0.text.isEmpty }
    }
}
