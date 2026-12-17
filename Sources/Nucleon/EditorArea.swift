import SwiftUI

/// Der Editor besitzt die Inhaltsfläche. Bereiche liegen in nativen Split-Views, Tabs sind eine flache Leiste
/// mit Haarlinie, die Statusleiste eine ruhige Zeile am unteren Rand – keine Karten, keine Kapseln.
struct EditorArea: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        VStack(spacing: 0) {
            PaneTreeView(node: workspace.layout)
            if let doc = workspace.active {
                Divider()
                StatusBar(document: doc)
            }
        }
    }
}

struct PaneTreeView: View {
    let node: PaneLayout

    var body: some View {
        if let pane = node.pane {
            PaneView(pane: pane)
        } else if node.orientation == .sideBySide {
            HSplitView {
                ForEach(node.children) { child in
                    PaneTreeView(node: child).frame(minWidth: 160)
                }
            }
        } else {
            VSplitView {
                ForEach(node.children) { child in
                    PaneTreeView(node: child).frame(minHeight: 100)
                }
            }
        }
    }
}

struct PaneView: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane

    private var isFocused: Bool { workspace.focusedPaneID == pane.id }

    var body: some View {
        if let doc = pane.active {
            VStack(spacing: 0) {
                TabStrip(pane: pane, paneIsFocused: isFocused)
                Divider()
                EditorTextView(
                    document: doc,
                    paneID: pane.id,
                    wantsFocus: workspace.focusRequest == pane.id,
                    onFocus: { workspace.focusedPaneID = pane.id },
                    onFocusHandled: { workspace.focusRequest = nil }
                )
                .id("\(pane.id)-\(doc.id)-\(doc.url?.pathExtension ?? "")")
            }
        } else {
            ContentUnavailableView {
                Label("Keine Datei geöffnet", systemImage: "doc.text")
            } description: {
                Text("Wähle eine Datei in der Seitenleiste oder drücke ⌘P.")
            } actions: {
                Button("Datei öffnen …") { workspace.openDialog() }
            }
            .contentShape(Rectangle())
            .onTapGesture { workspace.focusedPaneID = pane.id }
        }
    }
}

private struct TabStrip: View {
    let pane: Pane
    let paneIsFocused: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(pane.documents) { doc in
                    TabItem(pane: pane, doc: doc, isActive: doc.id == pane.activeID, paneIsFocused: paneIsFocused)
                }
            }
        }
        .frame(height: 30)
    }
}

private struct TabItem: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane
    let doc: Document
    let isActive: Bool
    let paneIsFocused: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Button {
                pane.activeID = doc.id
                workspace.focusedPaneID = pane.id
            } label: {
                Text(doc.name)
                    .lineLimit(1)
                    .fontWeight(isActive ? .semibold : .regular)
                    .foregroundStyle(isActive && paneIsFocused ? .primary : .secondary)
            }
            .buttonStyle(.plain)

            Button { workspace.close(doc, in: pane) } label: {
                Image(systemName: doc.isDirty && !hovering ? "circle.fill" : "xmark")
                    .font(.system(size: doc.isDirty && !hovering ? 7 : 9, weight: .semibold))
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel("\(doc.name) schließen")
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .background(isActive ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)) // Zustand, kein Container
        .onHover { hovering = $0 }
    }
}

/// Statusleiste: Cursor, Sprache, Kodierung, Zeilenende.
private struct StatusBar: View {
    @Environment(Workspace.self) private var workspace
    let document: Document

    private var language: String {
        SyntaxHighlighter.languageName(forExtension: document.url?.pathExtension ?? "")
    }

    private var position: String {
        var text = "Zeile \(document.cursorLine), Spalte \(document.cursorColumn)"
        if document.selectionCount > 1 { text += " · \(document.selectionCount) Auswahlen" }
        if document.selectionLength > 0 { text += " · \(document.selectionLength) markiert" }
        return text
    }

    var body: some View {
        HStack(spacing: 16) {
            Button(position) { workspace.palette = .line }
                .buttonStyle(.plain)
                .help("Gehe zu Zeile (⌃G)")
            Spacer()
            Text(language)
            Text(document.encodingName)
            Text(document.lineEnding)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 22)
    }
}
