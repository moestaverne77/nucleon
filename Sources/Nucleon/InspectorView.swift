import SwiftUI

/// Angrenzende, untergeordnete Pane – kein schwebendes Panel.
struct InspectorView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if let doc = workspace.active {
            Form {
                Section(L("Datei")) {
                    LabeledContent(L("Name"), value: doc.name)
                    LabeledContent(L("Ordner"), value: doc.url?.deletingLastPathComponent().lastPathComponent ?? "–")
                    LabeledContent(L("Typ"), value: (doc.url?.pathExtension).flatMap { $0.isEmpty ? nil : $0 } ?? "–")
                }
                Section(L("Offene Dokumente")) {
                    ForEach(workspace.documents) { open in
                        Button {
                            workspace.activate(open)
                        } label: {
                            HStack {
                                Text(open.name).fontWeight(open.id == doc.id ? .semibold : .regular).lineLimit(1)
                                Spacer(minLength: 0)
                                if open.isDirty { Image(systemName: "circle.fill").font(.system(size: 7)).foregroundStyle(.secondary) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Section(L("Inhalt")) {
                    LabeledContent(L("Zeilen"), value: "\(doc.text.split(separator: "\n", omittingEmptySubsequences: false).count)")
                    LabeledContent(L("Wörter"), value: "\(doc.text.split(whereSeparator: \.isWhitespace).count)")
                    LabeledContent(L("Zeichen"), value: "\(doc.text.count)")
                    LabeledContent(L("Kodierung"), value: doc.encodingName)
                    LabeledContent(L("Status"), value: doc.isDirty ? L("Geändert") : L("Gespeichert"))
                }
            }
            .formStyle(.grouped)
        } else {
            ContentUnavailableView(L("Keine Auswahl"), systemImage: "info.circle")
        }
    }
}
