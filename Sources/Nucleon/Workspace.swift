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

    var active: Document? { documents.first { $0.id == activeID } }

    var allFiles: [URL] { tree.flatMap(\.allFiles) }

    func relativePath(_ url: URL) -> String {
        guard let root else { return url.lastPathComponent }
        return url.path.replacingOccurrences(of: root.path + "/", with: "")
    }

    // MARK: Ordner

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
    }

    func reloadTree() {
        if let root { tree = FileNode.scan(root) }
    }

    // MARK: Dokumente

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

    func saveActive() {
        guard let doc = active else { return }
        do { try doc.save() } catch { errorMessage = "Speichern fehlgeschlagen: \(error.localizedDescription)" }
    }

    func close(_ doc: Document) {
        guard let index = documents.firstIndex(where: { $0.id == doc.id }) else { return }
        documents.remove(at: index)
        if activeID == doc.id {
            activeID = documents.indices.contains(index) ? documents[index].id : documents.last?.id
        }
    }

    func closeActive() { if let doc = active { close(doc) } }
}

enum PaletteMode: String, Identifiable {
    case files, commands
    var id: String { rawValue }
}
