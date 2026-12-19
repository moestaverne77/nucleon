import SwiftUI

/// Native Einstellungen: `Form` mit gruppiertem Stil in Tabs, keine eigenen Panels.
/// Namen und Vorgaben folgen Atoms Einstellungen (Core, Editor und die mitgelieferten Pakete).
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label(L("Allgemein"), systemImage: "gearshape") }
            EditorSettings().tabItem { Label(L("Editor"), systemImage: "text.cursor") }
            SavingSettings().tabItem { Label(L("Speichern"), systemImage: "square.and.arrow.down") }
        }
        .frame(width: 540, height: 520)
    }
}

private struct GeneralSettings: View {
    @AppStorage("colorTheme") private var colorTheme = "system"
    @AppStorage("ignoredNames") private var ignoredNames = Prefs.defaultIgnoredNames
    @AppStorage("sortFoldersBeforeFiles") private var sortFolders = true
    @AppStorage("reopenProjectMenuCount") private var projectCount = 15
    @AppStorage("fileEncoding") private var fileEncoding = "utf8"
    @AppStorage("cursorPositionFormat") private var positionFormat = "%L:%C"
    @State private var themes = Theme.all()

    var body: some View {
        Form {
            Section(L("Darstellung")) {
                Picker(L("Sprache"), selection: Binding(get: { Localizer.shared.preference },
                                                         set: { Localizer.shared.preference = $0 })) {
                    Text(L("System")).tag("system")
                    Text("Deutsch").tag("de")
                    Text("English").tag("en")
                }
                Picker(L("Farbschema"), selection: $colorTheme) {
                    ForEach(themes) { theme in Text(theme.id == "system" ? L("Nucleon (System)") : theme.name).tag(theme.id) }
                }
                .onChange(of: colorTheme) { _, _ in Theme.applyAppearance() }
                Text(L("Eigene Farbschemata liegen als JSON in ~/.nucleon/themes (Menü Bearbeiten)."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Dateibaum")) {
                TextField(L("Ignorierte Namen"), text: $ignoredNames)
                Text(L("Kommagetrennt, mit * und ? als Platzhaltern. Gilt für Seitenleiste, Dateisuche und Projektsuche."))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(L("Ordner vor Dateien sortieren"), isOn: $sortFolders)
                Stepper(value: $projectCount, in: 1...30) {
                    LabeledContent(L("Zuletzt geöffnete Projekte"), value: "\(projectCount)")
                }
            }
            Section(L("Dateien")) {
                Picker(L("Standard-Kodierung"), selection: $fileEncoding) {
                    Text("UTF-8").tag("utf8")
                    Text("UTF-16").tag("utf16")
                    Text("Western (ISO 8859-1)").tag("latin1")
                    Text("Western (Mac Roman)").tag("macroman")
                    Text("Western (Windows 1252)").tag("windows1252")
                }
                TextField(L("Positionsanzeige"), text: $positionFormat)
                Text(L("%L steht für die Zeile, %C für die Spalte."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button(L("Auf Standardwerte zurücksetzen")) {
                    for key in Prefs.defaults.keys where key != "appLanguage" { UserDefaults.standard.removeObject(forKey: key) }
                    Theme.applyAppearance()
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct EditorSettings: View {
    @AppStorage("editorFontFamily") private var fontFamily = ""
    @AppStorage("editorFontSize") private var fontSize = 14.0
    @AppStorage("editorLineHeight") private var lineHeight = 1.5
    @AppStorage("editorTabLength") private var tabLength = 2
    @AppStorage("editorTabType") private var tabType = "auto"
    @AppStorage("editorSoftTabs") private var softTabs = true
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("editorWrapAtPreferred") private var wrapAtPreferred = false
    @AppStorage("editorPreferredLineLength") private var preferredLength = 80
    @AppStorage("wrapGuideColumn") private var guideColumn = 80
    @AppStorage("editorShowInvisibles") private var showInvisibles = false
    @AppStorage("editorAutoIndent") private var autoIndent = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("showGitMarks") private var showGitMarks = true
    @AppStorage("matchBrackets") private var matchBrackets = true
    @AppStorage("autocompleteBrackets") private var autocompleteBrackets = true
    @AppStorage("autocompleteSmartQuotes") private var smartQuotes = true
    @AppStorage("wrapSelectionsInBrackets") private var wrapSelections = true
    @AppStorage("spellCheck") private var spellCheck = false
    @AppStorage("autoSuggest") private var autoSuggest = true

    /// Alle installierten Familien mit fester Zeichenbreite; eine eigene, früher eingetragene Familie bleibt auswählbar.
    private var monospacedFamilies: [String] {
        let manager = NSFontManager.shared
        var names = manager.availableFontFamilies.filter { family in
            guard let members = manager.availableMembers(ofFontFamily: family), let first = members.first,
                  let font = NSFont(name: first[0] as? String ?? family, size: 12) else { return false }
            return font.isFixedPitch
        }
        if !fontFamily.isEmpty, !names.contains(fontFamily) { names.append(fontFamily) }
        return names.sorted()
    }

    var body: some View {
        Form {
            Section(L("Schrift")) {
                Picker(L("Schriftfamilie"), selection: $fontFamily) {
                    Text(L("Systemschrift (Monospace)")).tag("")
                    Divider()
                    ForEach(monospacedFamilies, id: \.self) { Text($0).tag($0) }
                }
                Stepper(value: $fontSize, in: 9...32, step: 1) {
                    LabeledContent(L("Schriftgröße"), value: "\(Int(fontSize)) pt")
                }
                Stepper(value: $lineHeight, in: 1.0...2.5, step: 0.1) {
                    LabeledContent(L("Zeilenhöhe"), value: String(format: "%.1f", lineHeight))
                }
                Toggle(L("Unsichtbare Zeichen anzeigen"), isOn: $showInvisibles)
            }
            Section(L("Einrückung")) {
                Stepper(value: $tabLength, in: 1...8) {
                    LabeledContent(L("Tab-Länge"), value: "\(tabLength)")
                }
                Picker(L("Tab-Typ"), selection: $tabType) {
                    Text(L("Automatisch")).tag("auto")
                    Text(L("Leerzeichen")).tag("soft")
                    Text(L("Tabulatoren")).tag("hard")
                }
                Toggle(L("Weiche Tabs, wenn nichts erkannt wird"), isOn: $softTabs)
                Toggle(L("Einrückung bei neuer Zeile übernehmen"), isOn: $autoIndent)
            }
            Section(L("Zeilen")) {
                Toggle(L("Zeilen umbrechen"), isOn: $wrapLines)
                Toggle(L("Bei bevorzugter Zeilenlänge umbrechen"), isOn: $wrapAtPreferred).disabled(!wrapLines)
                Stepper(value: $preferredLength, in: 20...400) {
                    LabeledContent(L("Bevorzugte Zeilenlänge"), value: "\(preferredLength)")
                }
                Stepper(value: $guideColumn, in: 0...400) {
                    LabeledContent(L("Hilfslinie bei Spalte"), value: guideColumn == 0 ? L("aus") : "\(guideColumn)")
                }
                Toggle(L("Zeilennummern anzeigen"), isOn: $showLineNumbers)
                Toggle(L("Git-Änderungen in der Randspalte"), isOn: $showGitMarks)
            }
            Section(L("Klammern")) {
                Toggle(L("Zusammengehörige Klammern hervorheben"), isOn: $matchBrackets)
                Toggle(L("Klammern automatisch schließen"), isOn: $autocompleteBrackets)
                Toggle(L("Anführungszeichen automatisch schließen"), isOn: $smartQuotes)
                Toggle(L("Auswahl beim Tippen einer Klammer einfassen"), isOn: $wrapSelections)
            }
            Section(L("Vervollständigung")) {
                Toggle(L("Wörter beim Tippen vorschlagen"), isOn: $autoSuggest)
                Text(L("Schlägt Wörter aus der geöffneten Datei vor. Return oder Tab übernimmt, Esc schließt. Von Hand: ⌥⎋."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section(L("Sonstiges")) {
                Toggle(L("Rechtschreibung während des Tippens prüfen"), isOn: $spellCheck)
            }
        }
        .formStyle(.grouped)
    }
}

private struct SavingSettings: View {
    @AppStorage("autosave") private var autosave = false
    @AppStorage("trimTrailingWhitespace") private var trim = true
    @AppStorage("ensureFinalNewline") private var finalNewline = true
    @AppStorage("keepMarkdownLinebreakWhitespace") private var keepMarkdown = true
    @AppStorage("ignoreWhitespaceOnlyLines") private var ignoreBlank = false

    var body: some View {
        Form {
            Section(L("Sichern")) {
                Toggle(L("Automatisch sichern, wenn Nucleon in den Hintergrund geht"), isOn: $autosave)
            }
            Section(L("Beim Speichern")) {
                Toggle(L("Leerzeichen am Zeilenende entfernen"), isOn: $trim)
                Toggle(L("Zwei Leerzeichen als Zeilenumbruch in Markdown behalten"), isOn: $keepMarkdown).disabled(!trim)
                Toggle(L("Zeilen nur aus Leerzeichen nicht anfassen"), isOn: $ignoreBlank).disabled(!trim)
                Toggle(L("Zeilenumbruch am Dateiende sicherstellen"), isOn: $finalNewline)
            }
        }
        .formStyle(.grouped)
    }
}
