import SwiftUI

/// Der Editor besitzt die Inhaltsfläche. Bereiche liegen in nativen Split-Views, Tabs sind eine flache Leiste
/// mit Haarlinie, die Statusleiste eine ruhige Zeile am unteren Rand – keine Karten, keine Kapseln.
struct EditorArea: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        PaneTreeView(node: workspace.layout)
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

/// Linker Einzug für Tab-Leiste und Statusleiste: beginnt dort, wo der Text beginnt
/// (Breite der Zeilennummern-Spalte plus Textrand). Ohne Zeilennummern bleibt ein kleiner Rand.
private func textColumnInset(showsLineNumbers: Bool, fontSize: Double) -> CGFloat {
    showsLineNumbers ? CGFloat(3) * CGFloat(fontSize * 0.62) + 22 + 8 : 12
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
                    pane: pane,
                    wantsFocus: workspace.focusRequest == pane.id,
                    onFocus: { workspace.focusedPaneID = pane.id },
                    onFocusHandled: { workspace.focusRequest = nil }
                )
                .id("\(pane.id)-\(doc.id)-\(doc.url?.pathExtension ?? "")")
                Divider()
                StatusBar(pane: pane, document: doc)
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
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("editorFontSize") private var fontSize = 13.0

    var body: some View {
        // Feste Zeile statt ScrollView: eine ScrollView verschiebt ihren Inhalt unter die Titelleiste,
        // der Tab-Hintergrund ragte dadurch über die Trennlinie. Viele Tabs werden schmaler, nicht gescrollt.
        HStack(spacing: 0) {
            ForEach(pane.documents) { doc in
                TabItem(pane: pane, doc: doc, isActive: doc.id == pane.activeID, paneIsFocused: paneIsFocused)
            }
            Spacer(minLength: 0)
        }
        // Der Tab beginnt genau an der Trennlinie der Zeilennummern-Spalte; sein Name steht dann am Textanfang
        // (Spaltenbreite + 8 pt Textrand = Tab-Einzug von 8 pt).
        .padding(.leading, max(textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize) - 8, 0))
        .frame(height: 30)
        .clipped()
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
                    .truncationMode(.middle)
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
        .padding(.horizontal, 8)
        .frame(maxWidth: 220)
        .frame(height: 30)
        .background(isActive ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)) // Zustand, kein Container
        .onHover { hovering = $0 }
    }
}

/// Statusleiste unter jedem Editor: Cursor, Sprache, Kodierung, Zeilenende.
private struct StatusBar: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane
    let document: Document
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("editorFontSize") private var fontSize = 13.0

    private var language: String {
        SyntaxHighlighter.languageName(forExtension: document.url?.pathExtension ?? "")
    }

    private var position: String {
        let c = pane.cursor
        var text = "Zeile \(c.line), Spalte \(c.column)"
        if c.selectionCount > 1 { text += " · \(c.selectionCount) Auswahlen" }
        if c.selectionLength > 0 { text += " · \(c.selectionLength) markiert" }
        return text
    }

    var body: some View {
        HStack(spacing: 16) {
            Button(position) {
                workspace.focusedPaneID = pane.id
                workspace.palette = .line
            }
            .buttonStyle(.plain)
            .help("Gehe zu Zeile (⌃G)")
            Spacer()
            Text(language)
            Text(document.encodingName)
            Text(document.lineEnding)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.leading, textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize))
        .padding(.trailing, 12)
        .frame(height: 22)
    }
}
