import SwiftUI
import AppKit

/// Pane-Map: ganzhohe Seitenleiste | Editorbereiche (teilbar) | optionaler Inspektor.
/// Jedes Fenster besitzt einen eigenen `Workspace`; sein Zustand wird pro Fenster gesichert (`SceneStorage`).
struct ContentView: View {
    @State private var workspace = Workspace()
    @SceneStorage("workspaceState") private var savedState = ""
    @State private var restored = false
    @State private var tips = TipJar.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var ws = workspace

        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 180, ideal: 240, max: 400)
        } detail: {
            EditorArea()
        }
        // Der Titel bleibt für Window-Menü und Mission Control erhalten, wird aber nicht in der Titelleiste gezeigt.
        .navigationTitle(workspace.root?.lastPathComponent ?? "Nucleon")
        .inspector(isPresented: $ws.showsInspector) {
            InspectorView()
                .inspectorColumnWidth(min: 200, ideal: 240, max: 360)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                // Trinkgeld: nur wenn es Produkte gibt (App-Store-Version), sonst würde der Knopf ins Leere führen.
                if !tips.products.isEmpty {
                    Button(L("Nucleon unterstützen"), systemImage: "heart") { openWindow(id: "support") }
                        .help(L("Nucleon unterstützen"))
                }
                Button(L("Datei öffnen"), systemImage: "magnifyingglass") { workspace.palette = .files }
                    .help(L("Datei öffnen (⌘P)"))
                Button(L("Inspektor"), systemImage: "sidebar.trailing") { workspace.showsInspector.toggle() }
                    .help(L("Inspektor ein- oder ausblenden (⌥⌘I)"))
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            workspace.openItems(urls.filter(\.isFileURL))
            return !urls.isEmpty
        }
        .onOpenURL { url in
            if url.isFileURL { workspace.openItems([url]) }
        }
        .sheet(item: $ws.palette) { mode in
            if mode == .projectSearch {
                ProjectSearchView()
            } else {
                QuickOpenView(mode: mode)
            }
        }
        .sheet(item: $ws.diffRequest) { request in
            DiffView(request: request)
        }
        .alert(L("Fehler"), isPresented: Binding(
            get: { workspace.errorMessage != nil },
            set: { if !$0 { workspace.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(workspace.errorMessage ?? "")
        }
        .overlay {
            if let name = workspace.opening {
                VStack(spacing: 10) {
                    ProgressView()
                    Text(L("„%@“ wird geöffnet …", name)).font(.callout)
                    Text(L("Große Dateien brauchen einen Moment.")).font(.caption).foregroundStyle(.secondary)
                }
                .padding(24)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .environment(workspace)
        .focusedSceneValue(workspace)
        .background(WindowAccessor { window in track(window) })
        .onAppear(perform: restoreState)
        .task { await tips.load() }
        // Dateibaum nachladen, wenn man aus einer anderen App zurückkommt (Dateien können sich geändert haben).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            workspace.reloadTree()
            workspace.checkExternalChanges()
        }
        // Autosave beim Verlassen der App (Einstellung).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            if UserDefaults.standard.bool(forKey: "autosave") { workspace.autosave() }
        }
        .onChange(of: workspace.snapshot()) { _, snapshot in
            guard restored, let data = try? JSONEncoder().encode(snapshot) else { return }
            savedState = String(decoding: data, as: UTF8.self)
        }
    }

    private func restoreState() {
        guard !restored else { return }
        Workspace.registry.add(workspace)
        if let data = savedState.data(using: .utf8), !savedState.isEmpty,
           let snapshot = try? JSONDecoder().decode(Workspace.Snapshot.self, from: data) {
            workspace.restore(snapshot)
        }
        restored = true
        DispatchQueue.main.async { workspace.offerRecovery() }
        if !Workspace.pendingURLs.isEmpty {
            workspace.openItems(Workspace.pendingURLs)
            Workspace.pendingURLs = []
        }
    }

    /// Merkt sich das Fenster, das zuletzt Key-Window war.
    private func track(_ window: NSWindow) {
        window.titleVisibility = .hidden
        let closeGuard = WindowCloseGuard()
        closeGuard.original = window.delegate
        closeGuard.workspace = workspace
        window.delegate = closeGuard
        workspace.closeGuard = closeGuard
        if window.isKeyWindow { Workspace.frontmost = workspace }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak workspace] _ in
            Workspace.frontmost = workspace
        }
    }
}

/// Gibt das NSWindow der umgebenden SwiftUI-Ansicht heraus.
private struct WindowAccessor: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window { onWindow(window) }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Fängt das Schließen des Fensters ab (rote Taste, ⇧⌘W) und fragt bei ungesicherten Änderungen nach.
/// Alles andere reicht er an den ursprünglichen SwiftUI-Delegate weiter.
final class WindowCloseGuard: NSObject, NSWindowDelegate {
    var original: NSWindowDelegate?
    weak var workspace: Workspace?

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if let workspace, !workspace.confirmWindowClose() { return false }
        return original?.windowShouldClose?(sender) ?? true
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) { return original }
        return super.forwardingTarget(for: aSelector)
    }
}
