import SwiftUI

/// Pane-Map: ganzhohe Seitenleiste | durchgehende Editorfläche | optionaler Inspektor.
/// Keine eigenen Rahmen, Karten oder Materialien – Fenster, Split-View und Toolbar liefern die Struktur.
struct ContentView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        @Bindable var ws = workspace

        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 180, ideal: 240, max: 400)
        } detail: {
            EditorArea()
        }
        .navigationTitle(workspace.root?.lastPathComponent ?? "Nucleon")
        .navigationSubtitle(workspace.active.map { doc in doc.url.map { workspace.relativePath($0) } ?? "Unbenannt" } ?? "")
        .inspector(isPresented: $ws.showsInspector) {
            InspectorView()
                .inspectorColumnWidth(min: 200, ideal: 240, max: 360)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Datei öffnen", systemImage: "magnifyingglass") { workspace.palette = .files }
                    .help("Datei öffnen (⌘P)")
                Button("Inspektor", systemImage: "sidebar.trailing") { workspace.showsInspector.toggle() }
                    .help("Inspektor ein- oder ausblenden (⌥⌘I)")
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            workspace.openItems(urls)
            return !urls.isEmpty
        }
        .sheet(item: $ws.palette) { mode in
            QuickOpenView(mode: mode)
        }
        .alert("Fehler", isPresented: Binding(
            get: { workspace.errorMessage != nil },
            set: { if !$0 { workspace.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(workspace.errorMessage ?? "")
        }
    }
}
