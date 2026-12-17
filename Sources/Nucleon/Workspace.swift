import AppKit
import Observation

@Observable
final class Workspace {
    /// Gemeinsamer Zustand für Fenster und AppDelegate (Finder-„Öffnen mit“, Dock-Drop).
    static let shared = Workspace()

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
        openItems(panel.urls)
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
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > 200_000_000 {
            errorMessage = "„\(url.lastPathComponent)“ ist größer als 200 MB und wird nicht geöffnet."
            return
        }
        do {
            let doc = try Document(url: url)
            documents.append(doc)
            activeID = doc.id
        } catch {
            errorMessage = "„\(url.lastPathComponent)“ konnte nicht gelesen werden: \(error.localizedDescription)"
        }
    }

    /// Öffnet beliebige URLs: Ordner als Projekt, alles andere als Datei.
    func openItems(_ urls: [URL]) {
        for url in urls where url.isFileURL {
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if isDir.boolValue { openFolder(url) } else { open(url) }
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
            guard let data = doc.text.data(using: doc.encoding) else {
                errorMessage = "Der Text lässt sich nicht in \(doc.encodingName) speichern."
                return
            }
            try data.write(to: url, options: .atomic)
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
