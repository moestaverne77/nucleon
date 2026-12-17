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
                .onChange(of: selection) { _, url in
                    guard let url, let node = find(url, in: workspace.tree), !node.isDirectory else { return }
                    workspace.open(url)
                }
            }
        }
    }

    private func find(_ url: URL, in nodes: [FileNode]) -> FileNode? {
        for node in nodes {
            if node.url == url { return node }
            if let children = node.children, let hit = find(url, in: children) { return hit }
        }
        return nil
    }
}
