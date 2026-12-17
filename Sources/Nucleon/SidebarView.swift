import SwiftUI

/// Source-List ohne Karte: `List` + `.sidebar` liefert Material, Auswahl und Metriken des Systems.
struct SidebarView: View {
    @Environment(Workspace.self) private var workspace
    @State private var selection: URL?

    var body: some View {
        Group {
            if workspace.root == nil {
                ContentUnavailableView {
                    Label("Kein Ordner", systemImage: "folder")
                } description: {
                    Text("Öffne einen Projektordner, um Dateien zu sehen.")
                } actions: {
                    VStack(spacing: 8) {
                        Button("Ordner öffnen …") { workspace.chooseFolder() }
                        Button("Datei öffnen …") { workspace.openDialog() }
                    }
                }
            } else {
                List(workspace.tree, children: \.children, selection: $selection) { node in
                    Label(node.name, systemImage: node.isDirectory ? "folder" : "doc.text")
                }
                .listStyle(.sidebar)
                .contextMenu(forSelectionType: URL.self) { urls in
                    if let url = urls.first {
                        itemMenu(for: url)
                    } else if let root = workspace.root {
                        Button("Neue Datei …") { workspace.promptNewFile(in: root) }
                        Button("Neuer Ordner …") { workspace.promptNewFolder(in: root) }
                        Divider()
                        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([root]) }
                    }
                }
                .onChange(of: selection) { _, url in
                    guard let url, let node = find(url, in: workspace.tree), !node.isDirectory else { return }
                    workspace.open(url)
                }
            }
        }
    }

    @ViewBuilder
    private func itemMenu(for url: URL) -> some View {
        let isDirectory = find(url, in: workspace.tree)?.isDirectory ?? false
        let parent = isDirectory ? url : url.deletingLastPathComponent()
        Button("Neue Datei …") { workspace.promptNewFile(in: parent) }
        Button("Neuer Ordner …") { workspace.promptNewFolder(in: parent) }
        Divider()
        Button("Umbenennen …") { workspace.promptRename(url) }
        Button("Duplizieren") { workspace.duplicate(url) }
        Divider()
        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        Button("Pfad kopieren") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(url.path, forType: .string)
        }
        Divider()
        Button("In den Papierkorb legen", role: .destructive) { workspace.trash(url) }
    }

    private func find(_ url: URL, in nodes: [FileNode]) -> FileNode? {
        for node in nodes {
            if node.url == url { return node }
            if let children = node.children, let hit = find(url, in: children) { return hit }
        }
        return nil
    }
}
