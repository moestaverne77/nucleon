import SwiftUI

/// Angrenzende, untergeordnete Pane – kein schwebendes Panel.
struct InspectorView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if let doc = workspace.active {
            Form {
                Section("Datei") {
                    LabeledContent("Name", value: doc.name)
                    LabeledContent("Ordner", value: doc.url?.deletingLastPathComponent().lastPathComponent ?? "–")
                    LabeledContent("Typ", value: (doc.url?.pathExtension).flatMap { $0.isEmpty ? nil : $0 } ?? "–")
                }
                Section("Inhalt") {
                    LabeledContent("Zeilen", value: "\(doc.text.split(separator: "\n", omittingEmptySubsequences: false).count)")
                    LabeledContent("Wörter", value: "\(doc.text.split(whereSeparator: \.isWhitespace).count)")
                    LabeledContent("Zeichen", value: "\(doc.text.count)")
                    LabeledContent("Kodierung", value: doc.encodingName)
                    LabeledContent("Status", value: doc.isDirty ? "Geändert" : "Gespeichert")
                }
            }
            .formStyle(.grouped)
        } else {
            ContentUnavailableView("Keine Auswahl", systemImage: "info.circle")
        }
    }
}
