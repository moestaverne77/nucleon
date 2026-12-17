import SwiftUI

/// Native Einstellungen: `Form` mit gruppiertem Stil, keine eigenen Panels.
struct SettingsView: View {
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("showGitMarks") private var showGitMarks = true
    @AppStorage("matchBrackets") private var matchBrackets = true

    var body: some View {
        Form {
            Section("Editor") {
                Stepper(value: $fontSize, in: 9...32, step: 1) {
                    LabeledContent("Schriftgröße", value: "\(Int(fontSize)) pt")
                }
                Toggle("Zeilen umbrechen", isOn: $wrapLines)
                Toggle("Zeilennummern anzeigen", isOn: $showLineNumbers)
                Toggle("Git-Änderungen in der Randspalte", isOn: $showGitMarks)
                Toggle("Zusammengehörige Klammern hervorheben", isOn: $matchBrackets)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 290)
    }
}
