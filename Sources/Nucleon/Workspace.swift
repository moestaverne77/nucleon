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
    /// Name der Datei, die gerade geladen wird (große Dateien dauern etwas); `nil` = nichts im Gange.
    var opening: String?
    var showsInspector = false
    var palette: PaletteMode?
    var diffRequest: DiffRequest?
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
        panel.message = L("Dateien oder Ordner wählen")
        panel.prompt = L("Öffnen")
        guard panel.runModal() == .OK else { return }
        openItems(panel.urls)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = L("Projektordner wählen (einzelne Dateien öffnest du mit ⌘O)")
        panel.prompt = L("Ordner öffnen")
        if panel.runModal() == .OK, let url = panel.url { openFolder(url) }
    }

    func openFolder(_ url: URL) {
        // Sandbox: ein Ordner aus „Zuletzt geöffnet“ braucht seinen gemerkten Zugriff, ein frisch gewählter wird jetzt gemerkt.
        Bookmarks.restore(url.path)
        Bookmarks.remember(url)
        if Sandbox.isActive && !FileManager.default.isReadableFile(atPath: url.path) {
            errorMessage = L("Nucleon darf „%@“ nicht mehr lesen. Wähle den Ordner bitte über Datei → Ordner öffnen erneut.", url.lastPathComponent)
            return
        }
        let dirty = documents.filter(\.isDirty)
        if !dirty.isEmpty && !confirmClose(dirty) { return }
        root = url
        tree = FileNode.scan(url)
        let pane = Pane()
        layout = .leaf(pane)
        focusedPaneID = pane.id
        recentFolders.removeAll { $0 == url }
        recentFolders.insert(url, at: 0)
        recentFolders = Array(recentFolders.prefix(max(1, Prefs.int("reopenProjectMenuCount"))))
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
            Bookmarks.remember(url)
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if size > 200_000_000 {
                errorMessage = L("„%@“ ist größer als 200 MB und wird nicht geöffnet.", url.lastPathComponent)
                return
            }
            if size > 300_000 {
                // Große Datei: erst die Anzeige „Wird geöffnet“ zeigen, dann laden (das blockiert die Oberfläche eine Weile).
                opening = url.lastPathComponent
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                    guard let self else { return }
                    self.load(url, into: pane, line: line)
                    DispatchQueue.main.async { self.opening = nil }
                }
                return
            }
            load(url, into: pane, line: line)
            return
        }
        goToRequested(line, in: pane)
    }

    private func load(_ url: URL, into pane: Pane, line: Int?) {
        do {
            let doc = try Document(url: url)
            pane.documents.append(doc)
            pane.activeID = doc.id
            refreshGit(doc)
        } catch {
            errorMessage = L("„%@“ konnte nicht gelesen werden: %@", url.lastPathComponent, error.localizedDescription)
            return
        }
        goToRequested(line, in: pane)
    }

    private func goToRequested(_ line: Int?, in pane: Pane) {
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

    /// Sichert alle Dokumente mit Dateinamen (Autosave beim Verlassen der App).
    func autosave() {
        for doc in documents where doc.isDirty && doc.url != nil { save(doc) }
    }

    private func write(_ doc: Document, to url: URL) {
        let defaults = UserDefaults.standard
        doc.applySaveCleanup(trimTrailing: defaults.bool(forKey: "trimTrailingWhitespace"),
                             finalNewline: defaults.bool(forKey: "ensureFinalNewline"))
        do {
            guard let data = doc.text.data(using: doc.encoding) else {
                errorMessage = L("Der Text lässt sich nicht in %@ speichern.", doc.encodingName)
                return
            }
            let existed = FileManager.default.fileExists(atPath: url.path)
            try data.write(to: url, options: .atomic)
            if !existed { reloadTree() }
            doc.diskDate = Document.modificationDate(of: url)
            doc.isDirty = false
            Recovery.discard(doc)
            refreshGit(doc)
        } catch {
            errorMessage = L("Speichern fehlgeschlagen: %@", error.localizedDescription)
        }
    }

    // MARK: Änderungen von außen

    /// Wird beim Zurückwechseln in die App aufgerufen: Dateien, die anderswo geändert wurden, neu laden.
    /// Ungesicherte Änderungen werden nie stillschweigend überschrieben; dann fragt Nucleon nach.
    func checkExternalChanges() {
        for doc in documents {
            guard let url = doc.url, let current = Document.modificationDate(of: url),
                  let known = doc.diskDate, current != known else { continue }
            if !doc.isDirty {
                try? doc.reloadFromDisk()
                refreshGit(doc)
            } else {
                doc.diskDate = current
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = L("„%@“ wurde außerhalb von Nucleon geändert.", doc.name)
                alert.informativeText = L("Du hast hier ungesicherte Änderungen. Soll die Datei von der Festplatte neu geladen werden? Deine Änderungen gehen dann verloren.")
                alert.addButton(withTitle: L("Meine Fassung behalten"))
                alert.addButton(withTitle: L("Neu laden"))
                if alert.runModal() == .alertSecondButtonReturn {
                    try? doc.reloadFromDisk()
                    refreshGit(doc)
                }
            }
        }
    }

    // MARK: Schließen

    /// Fragt bei ungesicherten Änderungen nach. `true` = es darf weitergehen.
    func confirmClose(_ docs: [Document]) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = docs.count == 1
            ? L("„%@“ hat ungesicherte Änderungen.", docs[0].name)
            : L("%d Dokumente haben ungesicherte Änderungen.", docs.count)
        alert.informativeText = L("Möchtest du sie sichern, bevor du schließt?")
        alert.addButton(withTitle: L("Sichern"))
        alert.addButton(withTitle: L("Nicht sichern"))
        alert.addButton(withTitle: L("Abbrechen"))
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
        if !isOpenElsewhere(doc, besides: pane) { Recovery.discard(doc) }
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
        dirty.forEach { $0.isDirty = false; Recovery.discard($0) }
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
            doc.viewStates[fresh.id] = doc.viewStates[source.id]     // gleiche Stelle in beiden Ansichten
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
    /// Tabs werden als URL (`nucleon-tab:<Dokument>:<Bereich>`) gezogen. Dateien aus dem Finder sind ebenfalls URLs,
    /// so genügt ein einziges Ablageziel je Ansicht – ein reines Text-Ziel würde Finder-Drops abfangen und ablehnen.
    static func tabPayload(document: Document, pane: Pane) -> URL {
        URL(string: "nucleon-tab:\(document.id.uuidString):\(pane.id.uuidString)") ?? URL(fileURLWithPath: "/")
    }

    /// Verarbeitet Ablagen auf einem Bereich oder Tab: gezogene Tabs wandern, Dateien und Ordner aus dem Finder öffnen sich dort.
    @discardableResult
    func handleDrop(_ urls: [URL], on pane: Pane, at position: Int? = nil) -> Bool {
        var handled = false
        for url in urls {
            if url.scheme == "nucleon-tab" {
                if moveTab(url.absoluteString, to: pane, at: position) { handled = true }
            } else if url.isFileURL {
                focusedPaneID = pane.id
                openItems([url])
                handled = true
            }
        }
        return handled
    }

    /// Verschiebt einen gezogenen Tab in den Bereich `target`. Das Dokument bleibt offen, nichts wird geschlossen.
    @discardableResult
    func moveTab(_ payload: String, to target: Pane, at position: Int? = nil) -> Bool {
        let parts = payload.split(separator: ":").map(String.init)
        guard parts.count == 3, parts[0] == "nucleon-tab",
              let docID = UUID(uuidString: parts[1]), let sourceID = UUID(uuidString: parts[2]),
              let source = panes.first(where: { $0.id == sourceID }),
              let index = source.documents.firstIndex(where: { $0.id == docID }) else { return false }

        let doc = source.documents[index]

        // Reihenfolge innerhalb einer Leiste ändern: vor dem Tab einfügen, auf den gezogen wurde.
        if source === target {
            guard let position else { return false }
            let destination = index < position ? position - 1 : position
            guard destination != index else { return false }
            target.documents.remove(at: index)
            target.documents.insert(doc, at: min(destination, target.documents.count))
            target.activeID = doc.id
            return true
        }

        if !target.documents.contains(where: { $0.id == doc.id }) {
            if let position, position <= target.documents.count {
                target.documents.insert(doc, at: position)
            } else {
                target.documents.append(doc)
            }
        }
        target.activeID = doc.id
        if doc.viewStates[target.id] == nil { doc.viewStates[target.id] = doc.viewStates[source.id] }

        source.documents.remove(at: index)
        if source.activeID == doc.id {
            source.activeID = source.documents.indices.contains(index) ? source.documents[index].id : source.documents.last?.id
        }
        if source.documents.isEmpty && panes.count > 1 { removePane(source) }
        focusedPaneID = target.id
        focusRequest = target.id
        return true
    }

    /// Markdown-Vorschau neben dem Editor ein- oder ausschalten.
    func toggleMarkdownPreview() {
        let pane = focusedPane
        if pane.showsPreview { pane.showsPreview = false; return }
        guard let doc = pane.active else { return }
        let preview = Pane()
        preview.documents = [doc]
        preview.activeID = doc.id
        preview.showsPreview = true
        layout = layout.splitting(pane.id, orientation: .sideBySide, newPane: preview, before: false)
        focusedPaneID = pane.id          // Tastatur bleibt im Editor
    }

    /// Öffnet die Datei auf GitHub (oder kopiert den Link), an der Zeile des Cursors.
    func openOnGitHub(copyOnly: Bool) {
        guard let url = active?.url else { return }
        let line = focusedPane.cursor.line
        DispatchQueue.global(qos: .userInitiated).async {
            let link = GitDiff.githubURL(for: url, line: line)
            DispatchQueue.main.async {
                guard let link else {
                    self.errorMessage = L("Für diese Datei wurde kein GitHub-Repository gefunden.")
                    return
                }
                if copyOnly {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(link.absoluteString, forType: .string)
                } else {
                    NSWorkspace.shared.open(link)
                }
            }
        }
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
        if let path = snapshot.root { Bookmarks.restore(path) }
        if let path = snapshot.root, FileManager.default.fileExists(atPath: path) {
            root = URL(fileURLWithPath: path)
            tree = FileNode.scan(URL(fileURLWithPath: path))
        }
        var cache: [String: Document] = [:]

        func build(_ node: Node) -> PaneLayout {
            guard let orientation = node.orientation else {
                let pane = Pane()
                for path in node.files where Bookmarks.restore(path) && FileManager.default.fileExists(atPath: path) {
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

// MARK: Dateiaktionen im Dateibaum

extension Workspace {
    /// Fragt einen Namen ab (Alert mit Textfeld). `nil` bei Abbruch oder leerem Namen.
    static func promptText(title: String, message: String = "", defaultValue: String = "", confirm: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.stringValue = defaultValue
        alert.accessoryView = field
        alert.addButton(withTitle: confirm)
        alert.addButton(withTitle: L("Abbrechen"))
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let value = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func validName(_ name: String) -> Bool {
        if name.contains("/") || name.contains(":") || name == "." || name == ".." {
            errorMessage = L("Der Name darf weder „/“ noch „:“ enthalten.")
            return false
        }
        return true
    }

    func promptNewFile(in directory: URL) {
        guard let name = Workspace.promptText(title: L("Neue Datei"), message: L("Name der Datei in „%@“:", directory.lastPathComponent), confirm: L("Anlegen")),
              validName(name) else { return }
        let url = directory.appendingPathComponent(name)
        guard !FileManager.default.fileExists(atPath: url.path) else { errorMessage = L("„%@“ gibt es schon.", name); return }
        do {
            try Data().write(to: url)
            reloadTree()
            open(url)
        } catch { errorMessage = L("Anlegen fehlgeschlagen: %@", error.localizedDescription) }
    }

    func promptNewFolder(in directory: URL) {
        guard let name = Workspace.promptText(title: L("Neuer Ordner"), message: L("Name des Ordners in „%@“:", directory.lastPathComponent), confirm: L("Anlegen")),
              validName(name) else { return }
        do {
            try FileManager.default.createDirectory(at: directory.appendingPathComponent(name), withIntermediateDirectories: false)
            reloadTree()
        } catch { errorMessage = L("Anlegen fehlgeschlagen: %@", error.localizedDescription) }
    }

    /// Benennt eine Datei oder einen Ordner um (Name kommt aus dem Eingabefeld in der Seitenleiste).
    func rename(_ url: URL, to name: String) {
        guard name != url.lastPathComponent, validName(name) else { return }
        let target = url.deletingLastPathComponent().appendingPathComponent(name)
        guard !FileManager.default.fileExists(atPath: target.path) else { errorMessage = L("„%@“ gibt es schon.", name); return }
        do {
            try FileManager.default.moveItem(at: url, to: target)
            fileMoved(from: url, to: target)
            reloadTree()
        } catch { errorMessage = L("Umbenennen fehlgeschlagen: %@", error.localizedDescription) }
    }

    func duplicate(_ url: URL) {
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var counter = 1
        var target: URL
        repeat {
            let suffix = counter == 1 ? " " + L("Kopie") : " " + L("Kopie") + " \(counter)"
            target = url.deletingLastPathComponent().appendingPathComponent(base + suffix + (ext.isEmpty ? "" : "." + ext))
            counter += 1
        } while FileManager.default.fileExists(atPath: target.path)
        do {
            try FileManager.default.copyItem(at: url, to: target)
            reloadTree()
        } catch { errorMessage = L("Duplizieren fehlgeschlagen: %@", error.localizedDescription) }
    }

    /// Legt in den Papierkorb (wiederherstellbar). Offene Tabs der Datei bleiben stehen.
    func trash(_ url: URL) {
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            reloadTree()
        } catch { errorMessage = L("Papierkorb fehlgeschlagen: %@", error.localizedDescription) }
    }

    /// Offene Dokumente folgen einer umbenannten Datei oder einem umbenannten Ordner.
    func fileMoved(from old: URL, to new: URL) {
        for doc in documents {
            guard let current = doc.url else { continue }
            if current == old {
                doc.url = new
            } else if current.path.hasPrefix(old.path + "/") {
                doc.url = URL(fileURLWithPath: new.path + current.path.dropFirst(old.path.count))
            }
        }
    }
}

enum PaletteMode: String, Identifiable {
    case files, commands, line, projectSearch, symbols, snippets
    var id: String { rawValue }
}
