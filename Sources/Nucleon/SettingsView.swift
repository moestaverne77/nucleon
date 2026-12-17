import SwiftUI

/// Native Einstellungen: `Form` mit gruppiertem Stil, keine eigenen Panels.
struct SettingsView: View {
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true

    var body: some View {
        Form {
            Section("Editor") {
                Stepper(value: $fontSize, in: 9...32, step: 1) {
                    LabeledContent("Schriftgröße", value: "\(Int(fontSize)) pt")
                }
                Toggle("Zeilen umbrechen", isOn: $wrapLines)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 200)
    }
}
