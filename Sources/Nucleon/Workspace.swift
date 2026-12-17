import AppKit
import Observation

@Observable
final class Workspace {
    var root: URL?
    var tree: [FileNode] = []
    var documents: [Document] = []
    var activeID: Document.ID?
    var errorMessage: String?
    var showsInspector = false
    var palette: PaletteMode?
    var recentFolders: [URL] = (UserDefaults.standard.stringArray(forKey: "recentFolders") ?? [])
        .map { URL(fileURLWithPath: $0) }
    private var closedItems: [URL] = []

    var active: Document? { documents.first { $0.id == activeID } }
    var allFiles: [URL] { tree.flatMap(\.allFiles) }
    var canReopenLastItem: Bool { !closedItems.isEmpty }

    func relativePath(_ url: URL) -> String {
        guard let root else { return url.lastPathComponent }
        return url.path.replacingOccurrences(of: root.path + "/", with: "")
    }

    // MARK: Öffnen

    /// ⌘O – Datei oder Ordner.
    func openDialog() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Öffnen"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if isDir.boolValue { openFolder(url) } else { open(url) }
        }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Öffnen"
        if panel.runModal() == .OK, let url = panel.url { openFolder(url) }
    }

    func openFolder(_ url: URL) {
        root = url
        tree = FileNode.scan(url)
        documents.removeAll()
        activeID = nil
        recentFolders.removeAll { $0 == url }
        recentFolders.insert(url, at: 0)
        recentFolders = Array(recentFolders.prefix(10))
        persistRecents()
    }

    func clearRecentFolders() {
        recentFolders = []
        persistRecents()
    }

    private func persistRecents() {
        UserDefaults.standard.set(recentFolders.map(\.path), forKey: "recentFolders")
    }

    func reloadTree() {
        if let root { tree = FileNode.scan(root) }
    }

    func open(_ url: URL) {
        if let existing = documents.first(where: { $0.url == url }) {
            activeID = existing.id
            return
        }
        do {
            let doc = try Document(url: url)
            documents.append(doc)
            activeID = doc.id
        } catch {
            errorMessage = "„\(url.lastPathComponent)“ konnte nicht als Text geöffnet werden."
        }
    }

    func newFile() {
        let doc = Document()
        documents.append(doc)
        activeID = doc.id
    }

    func reopenLastItem() {
        guard let url = closedItems.popLast() else { return }
        open(url)
    }

    // MARK: Speichern

    func save(_ doc: Document) {
        guard let url = doc.url else { saveAs(doc); return }
        write(doc, to: url)
    }

    func saveActive() { if let doc = active { save(doc) } }

    func saveActiveAs() { if let doc = active { saveAs(doc) } }

    func saveAs(_ doc: Document) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.name
        if let dir = doc.url?.deletingLastPathComponent() ?? root { panel.directoryURL = dir }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        write(doc, to: url)
        doc.url = url
        reloadTree()
    }

    func saveAll() {
        for doc in documents where doc.isDirty { save(doc) }
    }

    private func write(_ doc: Document, to url: URL) {
        do {
            try doc.text.write(to: url, atomically: true, encoding: .utf8)
            doc.isDirty = false
        } catch {
            errorMessage = "Speichern fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    // MARK: Schließen

    func close(_ doc: Document) {
        guard let index = documents.firstIndex(where: { $0.id == doc.id }) else { return }
        if let url = doc.url { closedItems.append(url) }
        documents.remove(at: index)
        if activeID == doc.id {
            activeID = documents.indices.contains(index) ? documents[index].id : documents.last?.id
        }
    }

    func closeActive() { if let doc = active { close(doc) } }
}

enum PaletteMode: String, Identifiable {
    case files, commands, line
    var id: String { rawValue }
}
