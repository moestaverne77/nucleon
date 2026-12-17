import SwiftUI

/// Native Einstellungen: `Form` mit gruppiertem Stil, keine eigenen Panels.
struct SettingsView: View {
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("showGitMarks") private var showGitMarks = true
    @AppStorage("matchBrackets") private var matchBrackets = true
    @AppStorage("spellCheck") private var spellCheck = false
    @AppStorage("autosave") private var autosave = false
    @AppStorage("trimTrailingWhitespace") private var trimTrailingWhitespace = false
    @AppStorage("ensureFinalNewline") private var ensureFinalNewline = false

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
                Toggle("Rechtschreibung während des Tippens prüfen", isOn: $spellCheck)
            }
            Section("Speichern") {
                Toggle("Automatisch sichern, wenn Nucleon in den Hintergrund geht", isOn: $autosave)
                Toggle("Leerzeichen am Zeilenende entfernen", isOn: $trimTrailingWhitespace)
                Toggle("Zeilenumbruch am Dateiende sicherstellen", isOn: $ensureFinalNewline)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 440)
    }
}
