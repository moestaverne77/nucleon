import AppKit
import Observation

enum PaneDirection { case up, down, left, right }

@Observable
final class Workspace {
    /// Registrierte Fenster-Zustände (für „Beenden“ mit ungesicherten Änderungen).
    static let registry = NSHashTable<Workspace>.weakObjects()
    /// Zustand des Fensters, das zuletzt Key-Window war (Finder-„Öffnen mit“, Menü ohne Fokus).
    static weak var frontmost: Workspace?
    /// Dateien, die geöffnet werden sollen, bevor ein Fenster existiert.
    static var pendingURLs: [URL] = []

    var root: URL?
    var tree: [FileNode] = []
    var layout: PaneLayout
    var focusedPaneID: UUID
    /// Bereich, der die Tastatur übernehmen soll (wird von der Ansicht gelesen und gelöscht).
    var focusRequest: UUID?
    var errorMessage: String?
    var showsInspector = false
    var palette: PaletteMode?
    var recentFolders: [URL] = (UserDefaults.standard.stringArray(forKey: "recentFolders") ?? [])
        .map { URL(fileURLWithPath: $0) }
    private var closedItems: [URL] = []
    /// Hält den Delegate, der das Schließen des Fensters absichert (das Fenster selbst hält ihn nur schwach).
    @ObservationIgnored var closeGuard: AnyObject?

    init() {
        let pane = Pane()
        layout = .leaf(pane)
        focusedPaneID = pane.id
    }

    // MARK: Ableitungen

    var panes: [Pane] { layout.panes }
    var focusedPane: Pane { panes.first { $0.id == focusedPaneID } ?? panes[0] }
    var active: Document? { focusedPane.active }
    var allFiles: [URL] { tree.flatMap(\.allFiles) }
    var canReopenLastItem: Bool { !closedItems.isEmpty }
    var hasMultiplePanes: Bool { panes.count > 1 }

    /// Alle offenen Dokumente, jedes nur einmal.
    var documents: [Document] {
        var seen = Set<UUID>()
        return panes.flatMap { $0.documents }.filter { seen.insert($0.id).inserted }
    }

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
        panel.allowedContentTypes = [.item]          // jede Datei, egal welcher Typ
        panel.treatsFilePackagesAsDirectories = true // auch Paketinhalte (.app, .pkg) erreichbar
        panel.message = "Dateien oder Ordner wählen"
        panel.prompt = "Öffnen"
        guard panel.runModal() == .OK else { return }
        openItems(panel.urls)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Projektordner wählen (einzelne Dateien öffnest du mit ⌘O)"
        panel.prompt = "Ordner öffnen"
        if panel.runModal() == .OK, let url = panel.url { openFolder(url) }
    }

    func openFolder(_ url: URL) {
        let dirty = documents.filter(\.isDirty)
        if !dirty.isEmpty && !confirmClose(dirty) { return }
        root = url
        tree = FileNode.scan(url)
        let pane = Pane()
        layout = .leaf(pane)
        focusedPaneID = pane.id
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

    /// Öffnet beliebige URLs: Ordner als Projekt, alles andere als Datei.
    func openItems(_ urls: [URL]) {
        for url in urls where url.isFileURL {
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if isDir.boolValue { openFolder(url) } else { open(url) }
        }
    }

    /// Öffnet eine Datei im fokussierten Bereich, optional an einer Zeile.
    func open(_ url: URL, line: Int? = nil) {
        let pane = focusedPane
        if let existing = pane.documents.first(where: { $0.url == url }) {
            pane.activeID = existing.id
        } else if let shared = documents.first(where: { $0.url == url }) {
            pane.documents.append(shared)
            pane.activeID = shared.id
        } else {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if size > 200_000_000 {
                errorMessage = "„\(url.lastPathComponent)“ ist größer als 200 MB und wird nicht geöffnet."
                return
            }
            do {
                let doc = try Document(url: url)
                pane.documents.append(doc)
                pane.activeID = doc.id
                refreshGit(doc)
            } catch {
                errorMessage = "„\(url.lastPathComponent)“ konnte nicht gelesen werden: \(error.localizedDescription)"
                return
            }
        }
        if let line {
            focusRequest = pane.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { EditorActions.goToLine(line) }
        }
    }

    func newFile() {
        let doc = Document()
        focusedPane.documents.append(doc)
        focusedPane.activeID = doc.id
        focusRequest = focusedPane.id
    }

    func reopenLastItem() {
        guard let url = closedItems.popLast() else { return }
        open(url)
    }

    func refreshGit(_ doc: Document) {
        guard let url = doc.url else { return }
        GitDiff.marks(for: url) { marks in
            doc.gitMarks = marks
            NotificationCenter.default.post(name: .gitMarksChanged, object: doc)
        }
    }

    /// Nach „Alle ersetzen“: geänderte Dateien neu laden (ungesicherte Dokumente bleiben unangetastet).
    func reloadOpenDocuments(_ urls: Set<URL>) {
        for doc in documents where !doc.isDirty {
            guard let url = doc.url, urls.contains(url) else { continue }
            try? doc.reloadFromDisk()
            refreshGit(doc)
        }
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
        refreshGit(doc)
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
            refreshGit(doc)
        } catch {
            errorMessage = "Speichern fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    // MARK: Schließen

    /// Fragt bei ungesicherten Änderungen nach. `true` = es darf weitergehen.
    func confirmClose(_ docs: [Document]) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = docs.count == 1
            ? "„\(docs[0].name)“ hat ungesicherte Änderungen."
            : "\(docs.count) Dokumente haben ungesicherte Änderungen."
        alert.informativeText = "Möchtest du sie sichern, bevor du schließt?"
        alert.addButton(withTitle: "Sichern")
        alert.addButton(withTitle: "Nicht sichern")
        alert.addButton(withTitle: "Abbrechen")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            for doc in docs { save(doc) }
            return !docs.contains { $0.isDirty }
        case .alertSecondButtonReturn:
            return true
        default:
            return false
        }
    }

    private func isOpenElsewhere(_ doc: Document, besides pane: Pane) -> Bool {
        panes.contains { other in
            other !== pane && other.documents.contains { $0.id == doc.id }
        }
    }

    func close(_ doc: Document, in pane: Pane? = nil) {
        let pane = pane ?? focusedPane
        guard let index = pane.documents.firstIndex(where: { $0.id == doc.id }) else { return }
        if doc.isDirty && !isOpenElsewhere(doc, besides: pane) && !confirmClose([doc]) { return }
        if let url = doc.url { closedItems.append(url) }
        pane.documents.remove(at: index)
        if pane.activeID == doc.id {
            pane.activeID = pane.documents.indices.contains(index) ? pane.documents[index].id : pane.documents.last?.id
        }
        if pane.documents.isEmpty && panes.count > 1 { removePane(pane) }
    }

    func closeActive() { if let doc = active { close(doc) } }

    /// Fenster schließen: bei ungesicherten Änderungen nachfragen. `true` = Fenster darf zugehen.
    func confirmWindowClose() -> Bool {
        let dirty = documents.filter(\.isDirty)
        guard !dirty.isEmpty else { return true }
        guard confirmClose(dirty) else { return false }
        // „Nicht sichern“ gewählt: nicht noch einmal beim Beenden nachfragen.
        dirty.forEach { $0.isDirty = false }
        return true
    }

    // MARK: Bereiche

    /// Teilt den fokussierten Bereich. Mit `move` wandert der aktive Tab in den neuen Bereich;
    /// hat der Bereich nur diesen einen Tab, oder ist `move` aus, bleibt er auch im alten Bereich (Kopie).
    func split(_ direction: PaneDirection, move: Bool = true) {
        let source = focusedPane
        let fresh = Pane()
        if let doc = source.active {
            fresh.documents = [doc]
            fresh.activeID = doc.id
            if move, let index = source.documents.firstIndex(where: { $0.id == doc.id }), source.documents.count > 1 {
                source.documents.remove(at: index)
                source.activeID = source.documents.indices.contains(index)
                    ? source.documents[index].id
                    : source.documents.last?.id
            }
        }
        let orientation: PaneLayout.Orientation = (direction == .left || direction == .right) ? .sideBySide : .stacked
        let before = direction == .left || direction == .up
        layout = layout.splitting(source.id, orientation: orientation, newPane: fresh, before: before)
        focusedPaneID = fresh.id
        focusRequest = fresh.id
    }

    /// Text, der beim Ziehen eines Tabs transportiert wird.
    static func tabPayload(document: Document, pane: Pane) -> String {
        "nucleon-tab:\(document.id.uuidString):\(pane.id.uuidString)"
    }

    /// Verschiebt einen gezogenen Tab in den Bereich `target`. Das Dokument bleibt offen, nichts wird geschlossen.
    @discardableResult
    func moveTab(_ payload: String, to target: Pane) -> Bool {
        let parts = payload.split(separator: ":").map(String.init)
        guard parts.count == 3, parts[0] == "nucleon-tab",
              let docID = UUID(uuidString: parts[1]), let sourceID = UUID(uuidString: parts[2]),
              let source = panes.first(where: { $0.id == sourceID }), source !== target,
              let index = source.documents.firstIndex(where: { $0.id == docID }) else { return false }

        let doc = source.documents[index]
        if !target.documents.contains(where: { $0.id == doc.id }) { target.documents.append(doc) }
        target.activeID = doc.id

        source.documents.remove(at: index)
        if source.activeID == doc.id {
            source.activeID = source.documents.indices.contains(index) ? source.documents[index].id : source.documents.last?.id
        }
        if source.documents.isEmpty && panes.count > 1 { removePane(source) }
        focusedPaneID = target.id
        focusRequest = target.id
        return true
    }

    func closePane() {
        guard panes.count > 1 else { return }
        let pane = focusedPane
        let exclusive = pane.documents.filter { $0.isDirty && !isOpenElsewhere($0, besides: pane) }
        if !exclusive.isEmpty && !confirmClose(exclusive) { return }
        removePane(pane)
    }

    private func removePane(_ pane: Pane) {
        let before = panes
        let index = before.firstIndex { $0 === pane } ?? 0
        if let newLayout = layout.removing(pane.id) { layout = newLayout }
        let remaining = panes
        let target = remaining[min(index, remaining.count - 1)]
        focusedPaneID = target.id
        focusRequest = target.id
    }

    func focusPane(offset: Int) {
        let all = panes
        guard let index = all.firstIndex(where: { $0.id == focusedPaneID }), all.count > 1 else { return }
        let target = all[(index + offset + all.count) % all.count]
        focusedPaneID = target.id
        focusRequest = target.id
    }

    // MARK: Zustand sichern und wiederherstellen

    struct Node: Codable, Equatable {
        var orientation: String?        // nil = Blatt
        var files: [String] = []
        var active: String?
        var children: [Node] = []
    }

    struct Snapshot: Codable, Equatable {
        var root: String?
        var layout: Node
        var focusedIndex: Int
        var inspector: Bool
    }

    func snapshot() -> Snapshot {
        func node(_ l: PaneLayout) -> Node {
            if let pane = l.pane {
                return Node(orientation: nil,
                            files: pane.documents.compactMap { $0.url?.path },
                            active: pane.active?.url?.path,
                            children: [])
            }
            return Node(orientation: l.orientation == .sideBySide ? "h" : "v", files: [], active: nil,
                        children: l.children.map(node))
        }
        let index = panes.firstIndex { $0.id == focusedPaneID } ?? 0
        return Snapshot(root: root?.path, layout: node(layout), focusedIndex: index, inspector: showsInspector)
    }

    func restore(_ snapshot: Snapshot) {
        if let path = snapshot.root, FileManager.default.fileExists(atPath: path) {
            root = URL(fileURLWithPath: path)
            tree = FileNode.scan(URL(fileURLWithPath: path))
        }
        var cache: [String: Document] = [:]

        func build(_ node: Node) -> PaneLayout {
            guard let orientation = node.orientation else {
                let pane = Pane()
                for path in node.files where FileManager.default.fileExists(atPath: path) {
                    let doc: Document
                    if let known = cache[path] { doc = known }
                    else if let loaded = try? Document(url: URL(fileURLWithPath: path)) {
                        cache[path] = loaded
                        refreshGit(loaded)
                        doc = loaded
                    } else { continue }
                    pane.documents.append(doc)
                    if doc.url?.path == node.active { pane.activeID = doc.id }
                }
                if pane.activeID == nil { pane.activeID = pane.documents.first?.id }
                return .leaf(pane)
            }
            let kids = node.children.map(build)
            return kids.count == 1 ? kids[0] : .split(orientation == "h" ? .sideBySide : .stacked, kids)
        }

        layout = build(snapshot.layout)
        let all = panes
        focusedPaneID = all[min(max(snapshot.focusedIndex, 0), all.count - 1)].id
        showsInspector = snapshot.inspector
    }
}

enum PaletteMode: String, Identifiable {
    case files, commands, line, projectSearch
    var id: String { rawValue }
}
