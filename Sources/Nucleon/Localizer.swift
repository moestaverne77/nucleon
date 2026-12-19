import SwiftUI
import AppKit
import Observation

/// Zwei Sprachen: Deutsch (die Schlüssel im Code) und Englisch (Wörterbuch unten).
/// Vorauswahl ist die Systemsprache, einstellbar unter Einstellungen → Allgemein.
final class Localizer: Observable {
    static let shared = Localizer()
    private let registrar = ObservationRegistrar()

    /// Setzt die Titel der eigenen Hauptmenüs („Auswahl“, „Suchen“) in der aktuellen Sprache.
    static func retitleMenus() {
        guard let items = NSApp.mainMenu?.items else { return }
        let pairs = [("Auswahl", "Selection"), ("Suchen", "Find")]
        for (de, en) in pairs {
            for item in items where item.title == de || item.title == en {
                let title = L(de)
                if item.title != title { item.title = title; item.submenu?.title = title }
            }
        }
    }

    /// "system", "de" oder "en". Änderungen laden alle Ansichten neu, die `L()` benutzen.
    var preference: String {
        get {
            registrar.access(self, keyPath: \Localizer.preference)
            return UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        }
        set {
            registrar.withMutation(of: self, keyPath: \Localizer.preference) {
                UserDefaults.standard.set(newValue, forKey: "appLanguage")
                // Systemmenüs (Bearbeiten, Fenster …) folgen der Sprache erst nach einem Neustart.
                if newValue == "system" { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
                else { UserDefaults.standard.set([newValue], forKey: "AppleLanguages") }
            }
            // SwiftUI übernimmt die Titel eigener Menüs nicht von selbst; sie werden hier von Hand neu gesetzt.
            for delay in [0.05, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { Localizer.retitleMenus() }
            }
        }
    }

    var isEnglish: Bool {
        switch preference {
        case "en": return true
        case "de": return false
        default: return !(Locale.preferredLanguages.first ?? "en").hasPrefix("de")
        }
    }
}

/// Übersetzt einen deutschen Schlüssel. Mit Argumenten: `%@` für Text, `%d` für Zahlen.
func L(_ key: String, _ args: CVarArg...) -> String {
    let text = Localizer.shared.isEnglish ? (englishStrings[key] ?? key) : key
    if args.isEmpty { return text }
    // %d liest 32 Bit; Int ist 64 Bit – deshalb umwandeln.
    let converted: [CVarArg] = args.map { ($0 as? Int).map { Int32(truncatingIfNeeded: $0) } ?? $0 }
    return String(format: text, arguments: converted)
}

private let englishStrings: [String: String] = [
    // Menüs
    "Datei": "File", "Auswahl": "Selection", "Suchen": "Find", "Bereiche": "Panes", "Text": "Text", "Zeilen": "Lines",
    "Neues Fenster": "New Window", "Neue Datei": "New File", "Öffnen …": "Open…", "Ordner öffnen …": "Open Folder…",
    "Projekt erneut öffnen": "Reopen Project", "Projektverlauf löschen": "Clear Project History",
    "Zuletzt geschlossenes Objekt öffnen": "Reopen Last Closed Item",
    "Speichern": "Save", "Speichern unter …": "Save As…", "Alle sichern": "Save All",
    "Tab schließen": "Close Tab", "Bereich schließen": "Close Pane", "Fenster schließen": "Close Window",
    "Pfad kopieren": "Copy Path", "Auf GitHub öffnen": "Open on GitHub", "GitHub-Link kopieren": "Copy GitHub Link",
    "Wort vervollständigen": "Complete Word", "Kommentar umschalten": "Toggle Comment",
    "Einrücken": "Indent", "Ausrücken": "Outdent", "Zeile nach oben": "Move Line Up", "Zeile nach unten": "Move Line Down",
    "Zeilen duplizieren": "Duplicate Lines", "Zeile löschen": "Delete Line", "Zeilen verbinden": "Join Lines",
    "Großbuchstaben": "Uppercase", "Kleinbuchstaben": "Lowercase", "Zeichen vertauschen": "Transpose Characters",
    "Markdown-Vorschau": "Markdown Preview", "Markdown-Vorschau ein-/ausschalten": "Toggle Markdown Preview",
    "Nach oben teilen": "Split Up", "Nach unten teilen": "Split Down", "Nach links teilen": "Split Left", "Nach rechts teilen": "Split Right",
    "Teilen und Kopieren": "Split and Copy", "Nach oben": "Up", "Nach unten": "Down", "Nach links": "Left", "Nach rechts": "Right",
    "Nächster Bereich": "Next Pane", "Vorheriger Bereich": "Previous Pane",
    "Schrift vergrößern": "Increase Font Size", "Schrift verkleinern": "Decrease Font Size",
    "Schriftgröße zurücksetzen": "Reset Font Size", "Zeilen umbrechen": "Soft Wrap", "Zeilenumbruch": "Line wrapping", "Gefällt dir Nucleon?": "Enjoying Nucleon?", "Kleiner Kaffee": "Small Coffee", "Großer Kaffee": "Large Coffee", "Kaffee und Kuchen": "Coffee and Cake", "Nucleon darf „%@“ nicht mehr lesen. Wähle den Ordner bitte über Datei → Ordner öffnen erneut.": "Nucleon can no longer read “%@”. Please choose the folder again with File → Open Folder.", "Nucleon unterstützen": "Support Nucleon", "Nucleon unterstützen …": "Support Nucleon …", "Nucleon ist kostenlos und bleibt es. Wenn es dir gefällt, kannst du die Entwicklung freiwillig mit einem Trinkgeld unterstützen. Dafür wird keine Funktion freigeschaltet.": "Nucleon is free and stays free. If you like it, you can support its development with an optional tip. No feature is unlocked by it.", "Lade …": "Loading …", "Trinkgeld gibt es nur in der App-Store-Version von Nucleon.": "Tips are only available in the App Store version of Nucleon.", "Danke! Das freut mich sehr.": "Thank you! That means a lot.", "Der Kauf wartet auf Freigabe.": "The purchase is waiting for approval.", "Lizenzen": "Licenses", "Lizenzen und Danksagung …": "Licenses and Acknowledgements …", "„%@“ wurde außerhalb von Nucleon geändert.": "“%@” was changed outside Nucleon.", "Du hast hier ungesicherte Änderungen. Soll die Datei von der Festplatte neu geladen werden? Deine Änderungen gehen dann verloren.": "You have unsaved changes here. Reload the file from disk? Your changes will be lost.", "Meine Fassung behalten": "Keep my version", "„%@“ wird geöffnet …": "Opening “%@” …", "Große Dateien brauchen einen Moment.": "Large files take a moment.", "Aus": "Off", "Am Fensterrand": "At window edge", "Bei bevorzugter Zeilenlänge": "At preferred line length",
    "Inspektor ausblenden": "Hide Inspector", "Inspektor einblenden": "Show Inspector",
    "Nächstes Vorkommen auswählen": "Select Next Occurrence", "Alle Vorkommen auswählen": "Select All Occurrences",
    "Auswahl darüber hinzufügen": "Add Selection Above", "Auswahl darunter hinzufügen": "Add Selection Below",
    "Einzelne Auswahl": "Single Selection", "Auswahl in Zeilen teilen": "Split Selection into Lines",
    "Zeile auswählen": "Select Line", "Wort auswählen": "Select Word",
    "Bis Dokumentanfang auswählen": "Select to Beginning of Document", "Bis Dokumentende auswählen": "Select to End of Document",
    "Bis Zeilenanfang auswählen": "Select to Beginning of Line", "Bis Zeilenende auswählen": "Select to End of Line",
    "Bis Wortanfang auswählen": "Select to Beginning of Word", "Bis Wortende auswählen": "Select to End of Word",
    "Suchen …": "Find…", "Suchen und Ersetzen …": "Find and Replace…", "In Projekt suchen …": "Find in Project…",
    "Nächster Treffer": "Find Next", "Vorheriger Treffer": "Find Previous", "Auswahl für Suche verwenden": "Use Selection for Find",
    "Gehe zu Zeile …": "Go to Line…", "Gehe zu Symbol …": "Go to Symbol…", "Datei öffnen …": "Open File…", "Befehlspalette …": "Command Palette…",
    "Nucleon auf GitHub": "Nucleon on GitHub", "Problem melden …": "Report an Issue…",
    // Fenster, Seitenleiste
    "Datei öffnen": "Open File", "Datei öffnen (⌘P)": "Open File (⌘P)", "Inspektor": "Inspector",
    "Inspektor ein- oder ausblenden (⌥⌘I)": "Show or hide the inspector (⌥⌘I)", "Fehler": "Error",
    "Kein Ordner": "No Folder", "Öffne einen Projektordner, um Dateien zu sehen.": "Open a project folder to see its files.",
    "Neue Datei …": "New File…", "Neuer Ordner …": "New Folder…", "Neuer Ordner": "New Folder", "Im Finder zeigen": "Show in Finder",
    "Umbenennen …": "Rename…", "Umbenennen": "Rename", "Duplizieren": "Duplicate", "In den Papierkorb legen": "Move to Trash",
    "Keine Datei geöffnet": "No File Open", "Wähle eine Datei in der Seitenleiste oder drücke ⌘P.": "Choose a file in the sidebar or press ⌘P.",
    "Alle Tabs": "All Tabs", "Weitere Tabs": "More Tabs", "Tabs nach links": "Scroll Tabs Left", "Tabs nach rechts": "Scroll Tabs Right", "%@ schließen": "Close %@",
    // Statusleiste
    "Zeile %d, Spalte %d": "Line %d, Column %d", "%d Auswahlen": "%d selections", "%d markiert": "%d selected",
    "Gehe zu Zeile (⌃G)": "Go to Line (⌃G)", "Automatisch nach Dateiendung": "Detect from File Extension",
    "Sprache für Syntax-Hervorhebung wählen": "Choose the syntax highlighting language", "Zeilenende umwandeln": "Convert line endings",
    "LF (Unix, macOS)": "LF (Unix, macOS)", "CRLF (Windows)": "CRLF (Windows)", "Klartext": "Plain Text", "Konfiguration": "Config", "Konfiguration (INI/CFG)": "Config (INI/CFG)", "Unbenannt": "Untitled", "Andere": "Other",
    // Inspektor
    "Keine Auswahl": "No Selection", "Name": "Name", "Ordner": "Folder", "Typ": "Type", "Inhalt": "Content", "Wörter": "Words",
    "Zeichen": "Characters", "Kodierung": "Encoding", "Status": "Status", "Geändert": "Modified", "Gespeichert": "Saved",
    // Suche
    "In Projekt suchen": "Find in Project", "Groß-/Kleinschreibung beachten": "Match case", "Regulärer Ausdruck": "Regular expression",
    "Nur ganze Wörter": "Whole words only", "Wort": "Word", "Ersetzen durch": "Replace with", "Alle ersetzen": "Replace All",
    "Kein Projekt": "No Project", "Öffne zuerst einen Ordner (⇧⌘O).": "Open a folder first (⇧⌘O).",
    "Suchbegriff eingeben": "Enter a search term", "Suche läuft …": "Searching…", "Keine Treffer": "No Results",
    "%@ Treffer in %d Dateien": "%@ results in %d files", "%d Treffer in %d Dateien ersetzen?": "Replace %d results in %d files?",
    "Die Dateien werden direkt auf der Platte geändert. Das lässt sich nicht rückgängig machen.": "The files are changed directly on disk. This cannot be undone.",
    "Ersetzen": "Replace", "Abbrechen": "Cancel", "%d Ersetzungen in %d Dateien.": "%d replacements in %d files.",
    "%d Dateien übersprungen (ungesicherte Änderungen oder nicht schreibbar).": "%d files skipped (unsaved changes or not writable).",
    // Palette
    "Ordner öffnen": "Open Folder", "Inspektor ein-/ausblenden": "Show/Hide Inspector", "Bereich rechts teilen": "Split Pane Right",
    "Bereich unten teilen": "Split Pane Down", "Bereich rechts teilen und kopieren": "Split Pane Right and Copy",
    "Dateibaum neu laden": "Reload File Tree", "Datei suchen": "Find a file", "Befehl eingeben": "Enter a command",
    "Zeilennummer eingeben": "Enter a line number", "Symbol suchen": "Find a symbol", "Zeile %d": "Line %d", "Gehe zu Zeile %d": "Go to Line %d",
    "Überschrift": "Heading", "Funktion": "Function",
    // Dateien, Dialoge
    "Dateien oder Ordner wählen": "Choose files or folders", "Öffnen": "Open",
    "Projektordner wählen (einzelne Dateien öffnest du mit ⌘O)": "Choose a project folder (open single files with ⌘O)",
    "„%@“ ist größer als 200 MB und wird nicht geöffnet.": "“%@” is larger than 200 MB and will not be opened.",
    "„%@“ konnte nicht gelesen werden: %@": "“%@” could not be read: %@",
    "Der Text lässt sich nicht in %@ speichern.": "The text cannot be saved as %@.", "Speichern fehlgeschlagen: %@": "Saving failed: %@",
    "„%@“ hat ungesicherte Änderungen.": "“%@” has unsaved changes.", "%d Dokumente haben ungesicherte Änderungen.": "%d documents have unsaved changes.",
    "Möchtest du sie sichern, bevor Nucleon beendet wird?": "Do you want to save them before Nucleon quits?",
    "Möchtest du sie sichern, bevor du schließt?": "Do you want to save them before closing?", "Sichern": "Save", "Nicht sichern": "Don’t Save",
    "Für diese Datei wurde kein GitHub-Repository gefunden.": "No GitHub repository was found for this file.",
    "Der Name darf weder „/“ noch „:“ enthalten.": "The name must not contain “/” or “:”.", "Anlegen": "Create",
    "Name der Datei in „%@“:": "Name of the file in “%@”:", "Name des Ordners in „%@“:": "Name of the folder in “%@”:",
    "„%@“ gibt es schon.": "“%@” already exists.", "Anlegen fehlgeschlagen: %@": "Creating failed: %@",
    "Umbenennen fehlgeschlagen: %@": "Renaming failed: %@", "Duplizieren fehlgeschlagen: %@": "Duplicating failed: %@",
    "Papierkorb fehlgeschlagen: %@": "Moving to Trash failed: %@", "Kopie": "copy",
    // Einstellungen
    "Editor": "Editor", "Schriftgröße": "Font Size", "Zeilennummern anzeigen": "Show line numbers",
    "Git-Änderungen in der Randspalte": "Show Git changes in the gutter", "Zusammengehörige Klammern hervorheben": "Highlight matching brackets",
    "Rechtschreibung während des Tippens prüfen": "Check spelling while typing",
    "Automatisch sichern, wenn Nucleon in den Hintergrund geht": "Save automatically when Nucleon goes to the background",
    "Leerzeichen am Zeilenende entfernen": "Remove trailing whitespace", "Zeilenumbruch am Dateiende sicherstellen": "Ensure a single newline at end of file",
    // Atom-Einstellungen, Faltung, Snippets
    "Allgemein": "General", "Darstellung": "Appearance", "Sprache": "Language", "System": "System", "Farbschema": "Color Theme",
    "Nucleon (System)": "Nucleon (System)",
    "Eigene Farbschemata liegen als JSON in ~/.nucleon/themes (Menü Bearbeiten).": "Custom color themes are JSON files in ~/.nucleon/themes (Edit menu).",
    "Dateibaum": "File Tree", "Ignorierte Namen": "Ignored Names",
    "Kommagetrennt, mit * und ? als Platzhaltern. Gilt für Seitenleiste, Dateisuche und Projektsuche.": "Comma-separated, with * and ? as wildcards. Applies to the sidebar, file search and project search.",
    "Ordner vor Dateien sortieren": "Sort folders before files", "Zuletzt geöffnete Projekte": "Recent projects",
    "Dateien": "Files", "Standard-Kodierung": "Default encoding", "Positionsanzeige": "Cursor position format",
    "%L steht für die Zeile, %C für die Spalte.": "%L stands for the line, %C for the column.",
    "Auf Standardwerte zurücksetzen": "Reset to Defaults",
    "Schrift": "Font", "Schriftfamilie": "Font family", "Systemschrift (Monospace)": "System font (monospaced)", "Zeilenhöhe": "Line height",
    "Unsichtbare Zeichen anzeigen": "Show invisible characters", "Einrückung": "Indentation", "Tab-Länge": "Tab length", "Tab-Typ": "Tab type",
    "Automatisch": "Automatic", "Leerzeichen": "Spaces", "Tabulatoren": "Tabs", "Weiche Tabs, wenn nichts erkannt wird": "Soft tabs when nothing is detected",
    "Einrückung bei neuer Zeile übernehmen": "Keep indentation on new lines", "Bei bevorzugter Zeilenlänge umbrechen": "Wrap at preferred line length",
    "Bevorzugte Zeilenlänge": "Preferred line length", "Hilfslinie bei Spalte": "Guide at column", "aus": "off", "Klammern": "Brackets",
    "Klammern automatisch schließen": "Close brackets automatically", "Vervollständigung": "Completion", "Wörter beim Tippen vorschlagen": "Suggest words while typing", "Schlägt Wörter aus der geöffneten Datei vor. Return oder Tab übernimmt, Esc schließt. Von Hand: ⌥⎋.": "Suggests words from the open file. Return or Tab accepts, Esc dismisses. Manually: ⌥⎋.", "Anführungszeichen automatisch schließen": "Close quotes automatically",
    "Auswahl beim Tippen einer Klammer einfassen": "Wrap selection when typing a bracket", "Sonstiges": "Other", 
    "Beim Speichern": "When Saving", "Zwei Leerzeichen als Zeilenumbruch in Markdown behalten": "Keep two trailing spaces as line break in Markdown",
    "Zeilen nur aus Leerzeichen nicht anfassen": "Leave whitespace-only lines alone",
    "Faltung": "Folding", "Falten": "Fold", "Auffalten": "Unfold", "Alle falten": "Fold All", "Alle auffalten": "Unfold All", "Ebene %d falten": "Fold Level %d",
    "Eigene Snippets bearbeiten …": "Edit Your Snippets…", "Theme-Ordner im Finder zeigen": "Show Themes Folder in Finder",
    "Nucleon Hilfe": "Nucleon Help", "Dateigröße": "File size",
    // BBEdit-Funktionen
    "Mit gesicherter Fassung vergleichen": "Compare with Saved Version", "Mit Datei vergleichen …": "Compare with File…",
    "Datei zum Vergleichen wählen": "Choose a file to compare", "%@: gesicherte Fassung und aktueller Text": "%@: saved version and current text",
    "%@ und %@": "%@ and %@", "Gesichert": "Saved", "Aktuell": "Current", "Nur Änderungen": "Only changes", "Fertig": "Done",
    "Keine Unterschiede": "No Differences", "Die Texte sind zu groß für den Vergleich.": "The texts are too large to compare.",
    "%d Zeilen geändert": "%d lines changed",
    "Offene Dokumente": "Open Documents",
    "%d ungesicherte Dokumente wiederherstellen?": "Restore %d unsaved documents?",
    "Nucleon wurde beendet, bevor der Text gesichert war.": "Nucleon quit before the text was saved.",
    "Wiederherstellen": "Restore", "Verwerfen": "Discard",
    "Neu laden mit Kodierung": "Reload with Encoding", "Speichern mit Kodierung": "Save with Encoding", "Kodierung wählen": "Choose encoding",
    "Ungesicherte Änderungen gehen verloren.": "Unsaved changes will be lost.",
    "Die Datei wird mit der gewählten Kodierung neu geladen.": "The file will be reloaded using the chosen encoding.",
    "Neu laden": "Reload", "Die Datei lässt sich nicht als %@ lesen.": "The file cannot be read as %@.",
    "Gehe zu Symbol (⌘R)": "Go to Symbol (⌘R)",
    "Snippet einfügen …": "Insert Snippet…", "Snippet suchen": "Find a snippet",
    "Zeilen sortieren": "Sort Lines", "Aufsteigend": "Ascending", "Absteigend": "Descending", "Reihenfolge umkehren": "Reverse Order",
    "Doppelte Zeilen entfernen": "Remove Duplicate Lines", "Leerzeilen entfernen": "Remove Blank Lines", "Zeilen nummerieren": "Number Lines",
    "Text umbrechen": "Hard Wrap Text", "Tabs in Leerzeichen": "Tabs to Spaces", "Einrückung in Tabs": "Indentation to Tabs",
    "Gerade Anführungszeichen": "Straighten Quotes", "Typografische Anführungszeichen": "Curl Quotes", "Erste Buchstaben groß": "Title Case",
    "Hilfslinie anzeigen": "Show Page Guide", "Verlauf löschen": "Clear History", "Frühere Suchen": "Recent searches",
]
