import SwiftUI

/// Der Editor besitzt die Inhaltsfläche. Tabs sind eine flache Leiste, getrennt durch eine Haarlinie –
/// keine Kapseln, keine Karten.
struct EditorArea: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if let doc = workspace.active {
            VStack(spacing: 0) {
                TabStrip()
                Divider()
                EditorTextView(document: doc)
                    .id("\(doc.id)-\(doc.url?.pathExtension ?? "")")
            }
        } else {
            ContentUnavailableView {
                Label("Keine Datei geöffnet", systemImage: "doc.text")
            } description: {
                Text("Wähle eine Datei in der Seitenleiste oder drücke ⌘P.")
            }
        }
    }
}

private struct TabStrip: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(workspace.documents) { doc in
                    TabItem(doc: doc, isActive: doc.id == workspace.activeID)
                }
            }
        }
        .frame(height: 30)
    }
}

private struct TabItem: View {
    @Environment(Workspace.self) private var workspace
    let doc: Document
    let isActive: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Button { workspace.activeID = doc.id } label: {
                Text(doc.name)
                    .lineLimit(1)
                    .fontWeight(isActive ? .semibold : .regular)
                    .foregroundStyle(isActive ? .primary : .secondary)
            }
            .buttonStyle(.plain)

            Button { workspace.close(doc) } label: {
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
