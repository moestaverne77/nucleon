import SwiftUI

/// Source-List ohne Karte: `List` + `.sidebar` liefert Material, Auswahl und Metriken des Systems.
struct SidebarView: View {
    @Environment(Workspace.self) private var workspace
    @State private var selection: URL?
    /// Datei oder Ordner, dessen Name gerade direkt in der Zeile bearbeitet wird (wie im Finder).
    @State private var renaming: URL?
    @State private var draft = ""
    @FocusState private var renameFocused: Bool

    var body: some View {
        Group {
            if workspace.root == nil {
                ContentUnavailableView {
                    Label(L("Kein Ordner"), systemImage: "folder")
                } description: {
                    Text(L("Öffne einen Projektordner, um Dateien zu sehen."))
                } actions: {
                    VStack(spacing: 8) {
                        Button(L("Ordner öffnen …")) { workspace.chooseFolder() }
                        Button(L("Datei öffnen …")) { workspace.openDialog() }
                    }
                }
            } else {
                List(workspace.tree, children: \.children, selection: $selection) { node in
                    if renaming == node.url {
                        HStack(spacing: 6) {
                            Image(systemName: node.isDirectory ? "folder" : "doc.text")
                            TextField("", text: $draft)
                                .textFieldStyle(.plain)
                                .focused($renameFocused)
                                .onSubmit { commitRename() }
                                .onExitCommand { renaming = nil }
                                .onChange(of: renameFocused) { _, focused in
                                    if !focused { commitRename() }
                                }
                                .accessibilityLabel(L("Umbenennen"))
                        }
                    } else {
                        Label(node.name, systemImage: node.isDirectory ? "folder" : "doc.text")
                    }
                }
                // Return benennt die ausgewählte Zeile um, wie im Finder.
                .onKeyPress(.return) {
                    guard renaming == nil, let url = selection else { return .ignored }
                    beginRename(url)
                    return .handled
                }
                .listStyle(.sidebar)
                // Die Markierung in der Seitenleiste folgt dem aktiven Tab (Auswahl öffnet nichts, das tut nur der Doppelklick).
                .onChange(of: workspace.active?.url) { _, url in
                    if let url, selection != url, find(url, in: workspace.tree) != nil { selection = url }
                }
                .contextMenu(forSelectionType: URL.self) { urls in
                    if let url = urls.first {
                        itemMenu(for: url)
                    } else if let root = workspace.root {
                        Button(L("Neue Datei …")) { workspace.promptNewFile(in: root) }
                        Button(L("Neuer Ordner …")) { workspace.promptNewFolder(in: root) }
                        Divider()
                        Button(L("Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([root]) }
                    }
                } primaryAction: { urls in
                    // Öffnen nur per Doppelklick, nie per einfachem Klick.
                    for url in urls {
                        guard let node = find(url, in: workspace.tree), !node.isDirectory else { continue }
                        workspace.open(url)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func itemMenu(for url: URL) -> some View {
        let isDirectory = find(url, in: workspace.tree)?.isDirectory ?? false
        let parent = isDirectory ? url : url.deletingLastPathComponent()
        Button(L("Neue Datei …")) { workspace.promptNewFile(in: parent) }
        Button(L("Neuer Ordner …")) { workspace.promptNewFolder(in: parent) }
        Divider()
        Button(L("Umbenennen")) { beginRename(url) }
        Button(L("Duplizieren")) { workspace.duplicate(url) }
        Divider()
        Button(L("Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        Button(L("Pfad kopieren")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(url.path, forType: .string)
        }
        Divider()
        Button(L("In den Papierkorb legen"), role: .destructive) { workspace.trash(url) }
    }

    private func beginRename(_ url: URL) {
        draft = url.lastPathComponent
        renaming = url
        DispatchQueue.main.async {
            renameFocused = true
            // Wie im Finder: nur der Name ohne Endung ist markiert.
            DispatchQueue.main.async {
                guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
                let stem = (url.lastPathComponent as NSString).deletingPathExtension.count
                editor.setSelectedRange(NSRange(location: 0, length: url.hasDirectoryPath || stem == 0 ? (url.lastPathComponent as NSString).length : stem))
            }
        }
    }

    private func commitRename() {
        guard let url = renaming else { return }
        renaming = nil
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { workspace.rename(url, to: name) }
    }

    private func find(_ url: URL, in nodes: [FileNode]) -> FileNode? {
        for node in nodes {
            if node.url == url { return node }
            if let children = node.children, let hit = find(url, in: children) { return hit }
        }
        return nil
    }
}
