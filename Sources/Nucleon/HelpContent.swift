import Foundation

/// Hilfetexte (Markdown) auf Deutsch und Englisch.
struct HelpTopic: Identifiable {
    let id: String
    let symbol: String
    let titleDE: String
    let titleEN: String
    let bodyDE: String
    let bodyEN: String

    var title: String { Localizer.shared.isEnglish ? titleEN : titleDE }
    var body: String { Localizer.shared.isEnglish ? bodyEN : bodyDE }
}

enum HelpContent {
    static let topics: [HelpTopic] = [
        HelpTopic(id: "start", symbol: "sparkles", titleDE: "Erste Schritte", titleEN: "Getting Started", bodyDE: """
        # Erste Schritte

        Nucleon ist ein nativer Mac-Texteditor, der Atom fortführt: links die Seitenleiste, in der Mitte der Editor, rechts auf Wunsch der Inspektor.

        - **Datei öffnen:** ⌘O. Jede Datei lässt sich öffnen, egal mit welcher Endung.
        - **Ordner als Projekt öffnen:** ⇧⌘O. Der Dateibaum erscheint links.
        - **Datei per Name finden:** ⌘P tippt sich durch alle Dateien des Projekts.
        - **Befehle finden:** ⇧⌘P öffnet die Befehlspalette.
        - **Neue Datei:** ⌘N. Sie heißt „Unbenannt“, bis du sie sicherst.
        - **Neues Fenster:** ⇧⌘N. Jedes Fenster hat sein eigenes Projekt und merkt sich seinen Zustand.

        Dateien lassen sich auch aus dem Finder auf das Fenster oder das Dock-Symbol ziehen. Über „Öffnen mit“ im Finder öffnest du jede Datei in Nucleon.
        """, bodyEN: """
        # Getting Started

        Nucleon is a native Mac text editor that carries Atom on: the sidebar on the left, the editor in the middle, and an optional inspector on the right.

        - **Open a file:** ⌘O. Any file can be opened, whatever its extension.
        - **Open a folder as a project:** ⇧⌘O. The file tree appears on the left.
        - **Find a file by name:** ⌘P searches all files of the project.
        - **Find commands:** ⇧⌘P opens the command palette.
        - **New file:** ⌘N. It is called “Untitled” until you save it.
        - **New window:** ⇧⌘N. Every window has its own project and remembers its state.

        You can also drag files from the Finder onto the window or the Dock icon. “Open With” in the Finder opens any file in Nucleon.
        """),

        HelpTopic(id: "files", symbol: "folder", titleDE: "Dateien und Projekte", titleEN: "Files and Projects", bodyDE: """
        # Dateien und Projekte

        - **Dateibaum:** Rechtsklick auf Dateien und Ordner für Neue Datei, Neuer Ordner, Umbenennen, Duplizieren, Im Finder zeigen, Pfad kopieren und In den Papierkorb legen.
        - **Ausgeblendet** wird, was unter Einstellungen → Allgemein → „Ignorierte Namen“ steht (zum Beispiel .git und node_modules). Punktdateien sind sichtbar.
        - **Zuletzt geöffnete Projekte:** Datei → Projekt erneut öffnen.
        - **Zuletzt geschlossenes Objekt:** ⇧⌘T öffnet den zuletzt geschlossenen Tab wieder.
        - **Speichern:** ⌘S, Speichern unter ⇧⌘S, alle sichern ⌥⌘S. Automatisches Sichern beim Wechsel in eine andere App ist in den Einstellungen einschaltbar.
        - **Auf GitHub öffnen:** Bearbeiten → Auf GitHub öffnen springt zur aktuellen Datei und Zeile im Repository; „GitHub-Link kopieren“ legt den Link in die Zwischenablage.
        - **Wiederherstellung:** Nach einem Absturz fragt Nucleon beim Start, ob ungesicherter Text wiederhergestellt werden soll.
        """, bodyEN: """
        # Files and Projects

        - **File tree:** Right-click files and folders for New File, New Folder, Rename, Duplicate, Show in Finder, Copy Path and Move to Trash.
        - **Hidden** are the names listed under Settings → General → “Ignored Names” (for example .git and node_modules). Dotfiles are visible.
        - **Recent projects:** File → Reopen Project.
        - **Last closed item:** ⇧⌘T reopens the most recently closed tab.
        - **Saving:** ⌘S, Save As ⇧⌘S, Save All ⌥⌘S. Saving automatically when you switch to another app can be turned on in Settings.
        - **Open on GitHub:** Edit → Open on GitHub jumps to the current file and line in the repository; “Copy GitHub Link” puts the link on the clipboard.
        - **Recovery:** After a crash, Nucleon asks at startup whether to restore unsaved text.
        """),

        HelpTopic(id: "panes", symbol: "rectangle.split.2x1", titleDE: "Bereiche und Tabs", titleEN: "Panes and Tabs", bodyDE: """
        # Bereiche und Tabs

        - **Teilen:** Darstellung → Bereiche. ⌥⌘← → ↑ ↓ teilt den Editor und verschiebt den aktiven Tab in den neuen Bereich. „Teilen und Kopieren“ lässt ihn in beiden liegen.
        - **Zwischen Bereichen wechseln:** ⌃⌥→ und ⌃⌥←.
        - **Tabs verschieben:** Ziehe einen Tab auf die Tab-Leiste eines anderen Bereichs, oder innerhalb der Leiste, um ihn umzusortieren.
        - **Viele Tabs:** Passen nicht alle in die Leiste, erscheint rechts ein Menü mit allen Tabs.
        - **Ein Dokument in zwei Bereichen:** Beide Ansichten teilen denselben Text, Änderungen erscheinen sofort in beiden.
        - **Inspektor:** ⌥⌘I zeigt Dateiinfos (Zeilen, Wörter, Zeichen, Kodierung) und die Liste der offenen Dokumente.
        - **Markdown-Vorschau:** ⌃⇧M schaltet bei Markdown-Dateien zwischen Text und Vorschau um.
        """, bodyEN: """
        # Panes and Tabs

        - **Splitting:** View → Panes. ⌥⌘← → ↑ ↓ splits the editor and moves the active tab into the new pane. “Split and Copy” leaves it in both.
        - **Switching panes:** ⌃⌥→ and ⌃⌥←.
        - **Moving tabs:** Drag a tab onto the tab bar of another pane, or within the bar to reorder it.
        - **Many tabs:** If they do not all fit, a menu with all tabs appears on the right.
        - **One document in two panes:** Both views share the same text; changes show up in both at once.
        - **Inspector:** ⌥⌘I shows file info (lines, words, characters, encoding) and the list of open documents.
        - **Markdown preview:** ⌃⇧M switches between text and preview for Markdown files.
        """),

        HelpTopic(id: "search", symbol: "magnifyingglass", titleDE: "Suchen und Ersetzen", titleEN: "Find and Replace", bodyDE: """
        # Suchen und Ersetzen

        - **In der Datei:** ⌘F zeigt die Suchleiste samt Ersetzen-Feld darunter. ⌘G und ⇧⌘G springen zum nächsten und vorherigen Treffer, ⌘E nimmt die Auswahl als Suchbegriff.
        - **Im Projekt:** ⇧⌘F. Optionen für Groß-/Kleinschreibung (Aa), regulären Ausdruck (.*) und ganze Wörter. Ein Klick auf einen Treffer öffnet die Stelle. „Alle ersetzen“ ändert die Dateien direkt auf der Platte und fragt vorher nach.
        - **Verlauf:** Das Uhr-Symbol im Suchfeld zeigt die letzten Suchen.
        - **Gehe zu Zeile:** ⌃G, oder ein Klick auf die Positionsanzeige unten links.
        - **Gehe zu Symbol:** ⌘R listet Funktionen, Klassen und Überschriften der Datei.
        - **Datei öffnen:** ⌘P mit Fuzzy-Suche, zum Beispiel „edview“ für EditorView.swift.
        """, bodyEN: """
        # Find and Replace

        - **In the file:** ⌘F shows the find bar with the Replace field right below. ⌘G and ⇧⌘G jump to the next and previous match, ⌘E uses the selection as the search term.
        - **In the project:** ⇧⌘F. Options for case (Aa), regular expression (.*) and whole words. Clicking a match opens that spot. “Replace All” changes the files directly on disk and asks first.
        - **History:** The clock icon in the search field shows recent searches.
        - **Go to line:** ⌃G, or click the position display at the bottom left.
        - **Go to symbol:** ⌘R lists the functions, classes and headings of the file.
        - **Open file:** ⌘P with fuzzy search, for example “edview” for EditorView.swift.
        """),

        HelpTopic(id: "editing", symbol: "text.cursor", titleDE: "Bearbeiten", titleEN: "Editing", bodyDE: """
        # Bearbeiten

        **Mehrfachauswahl**
        - ⌘D wählt das nächste Vorkommen des markierten Wortes hinzu, ⌥⌘A alle Vorkommen.
        - ⌃⌥⌘↑ und ⌃⌥⌘↓ setzen einen weiteren Cursor darüber oder darunter.
        - ⇧⌘L teilt eine Auswahl in Zeilen.

        **Zeilen**
        - ⌃⌘↑ und ⌃⌘↓ verschieben Zeilen, ⇧⌘D dupliziert, ⌃⇧K löscht, ⌘J verbindet.
        - ⌘] und ⌘[ rücken ein und aus. Tab mit mehreren markierten Zeilen rückt ebenfalls ein.
        - ⌥⌘C schaltet Kommentare um.

        **Automatik** (in den Einstellungen abschaltbar)
        - Klammern und Anführungszeichen schließen sich selbst; eine Auswahl wird beim Tippen einer Klammer eingefasst.
        - Eine neue Zeile übernimmt die Einrückung; zwischen { und } entstehen zwei Zeilen.

        **Textfunktionen** (Bearbeiten → Text)
        - Zeilen sortieren, doppelte Zeilen und Leerzeilen entfernen, Zeilen nummerieren.
        - Text umbrechen, Tabs in Leerzeichen und zurück, gerade oder typografische Anführungszeichen, erste Buchstaben groß.
        - Sie wirken auf die Auswahl, ohne Auswahl auf das ganze Dokument.

        **Weiteres:** ⌥⎋ vervollständigt ein Wort. Die Statusleiste unten wandelt das Zeilenende (LF/CRLF) um und wechselt die Kodierung.
        """, bodyEN: """
        # Editing

        **Multiple selections**
        - ⌘D adds the next occurrence of the selected word, ⌥⌘A all occurrences.
        - ⌃⌥⌘↑ and ⌃⌥⌘↓ add another cursor above or below.
        - ⇧⌘L splits a selection into lines.

        **Lines**
        - ⌃⌘↑ and ⌃⌘↓ move lines, ⇧⌘D duplicates, ⌃⇧K deletes, ⌘J joins.
        - ⌘] and ⌘[ indent and outdent. Tab with several lines selected indents as well.
        - ⌥⌘C toggles comments.

        **Automatic behavior** (can be turned off in Settings)
        - Brackets and quotes close themselves; a selection is wrapped when you type a bracket.
        - A new line keeps the indentation; between { and } two lines are created.

        **Text tools** (Edit → Text)
        - Sort lines, remove duplicate lines and blank lines, number lines.
        - Hard wrap text, tabs to spaces and back, straight or curly quotes, title case.
        - They work on the selection, or on the whole document if nothing is selected.

        **More:** ⌥⎋ completes a word. The status bar at the bottom converts line endings (LF/CRLF) and switches the encoding.
        """),

        HelpTopic(id: "snippets", symbol: "chevron.left.forwardslash.chevron.right", titleDE: "Faltung und Snippets", titleEN: "Folding and Snippets", bodyDE: """
        # Faltung und Snippets

        **Faltung**
        - Klick auf die Randspalte neben den Zeilennummern faltet einen Block (nach Einrückung); „⋯“ zeigt die gefaltete Stelle.
        - Darstellung → Faltung: ⌃⌥↑ faltet, ⌃⌥↓ faltet auf, mit ⇧ alle. „Ebene 1 bis 4 falten“ faltet nach Tiefe.

        **Snippets**
        - Kürzel tippen und Tab drücken, zum Beispiel „for“ oder „if“. Tab springt durch die Platzhalter, bis zum Ende.
        - ⌃⇧S öffnet die Snippet-Palette mit Suche. `$SELECTION` im Snippet steht für den markierten Text.
        - Mitgeliefert sind Atoms Snippets für JavaScript, Python, Go, Ruby, Shell, CSS, C und C++ sowie einige für Swift.
        - **Eigene Snippets:** Bearbeiten → Eigene Snippets bearbeiten … öffnet die Datei ~/.nucleon/snippets.json. Format: je Endung (oder * für alle) eine Liste mit name, prefix und body.
        - Syntax im Text: $1, $2 sind Stopps, ${1:Vorgabe} hat einen Vorgabetext, $0 ist das Ende.
        """, bodyEN: """
        # Folding and Snippets

        **Folding**
        - Clicking the gutter next to the line numbers folds a block (by indentation); “⋯” marks the folded spot.
        - View → Folding: ⌃⌥↑ folds, ⌃⌥↓ unfolds, with ⇧ for all. “Fold Level 1 to 4” folds by depth.

        **Snippets**
        - Type a prefix and press Tab, for example “for” or “if”. Tab jumps through the placeholders to the end.
        - ⌃⇧S opens the snippet palette with search. `$SELECTION` in a snippet stands for the selected text.
        - Atom’s snippets for JavaScript, Python, Go, Ruby, Shell, CSS, C and C++ are included, plus a few for Swift.
        - **Your own snippets:** Edit → Edit Your Snippets… opens the file ~/.nucleon/snippets.json. Format: per extension (or * for all) a list with name, prefix and body.
        - Syntax in the text: $1, $2 are stops, ${1:default} has default text, $0 is the end.
        """),

        HelpTopic(id: "languages", symbol: "paintpalette", titleDE: "Sprachen und Farbschemata", titleEN: "Languages and Color Themes", bodyDE: """
        # Sprachen und Farbschemata

        **Syntaxfärbung**
        - Sie richtet sich nach der Dateiendung. Unten rechts in der Statusleiste kannst du die Sprache von Hand wählen.
        - Mit Tree-sitter (genaue Färbung): Swift, JavaScript/JSX, TypeScript/TSX, Python, JSON, CSS, HTML, Bash, Go, Rust, Java, C, YAML, TOML.
        - Einfachere Färbung: weitere C-ähnliche Sprachen, Ruby, Markdown-Überschriften, Konfigurationsdateien (.cfg, .ini, .conf, .env …).
        - Sehr große Dateien werden nicht gefärbt.

        **Farbschemata**
        - Einstellungen → Allgemein → Farbschema: Nucleon (folgt dem System), One Dark, One Light, Solarized Dark.
        - Eigene Schemata: JSON-Dateien in ~/.nucleon/themes (Bearbeiten → Theme-Ordner im Finder zeigen). Felder: name, dark, background, foreground, keyword, type, string, number, comment, function, constant, property als Farben wie #282C34.
        """, bodyEN: """
        # Languages and Color Themes

        **Syntax highlighting**
        - It follows the file extension. At the bottom right of the status bar you can choose the language by hand.
        - With Tree-sitter (precise): Swift, JavaScript/JSX, TypeScript/TSX, Python, JSON, CSS, HTML, Bash, Go, Rust, Java, C, YAML, TOML.
        - Simpler highlighting: other C-like languages, Ruby, Markdown headings, config files (.cfg, .ini, .conf, .env …).
        - Very large files are not highlighted.

        **Color themes**
        - Settings → General → Color Theme: Nucleon (follows the system), One Dark, One Light, Solarized Dark.
        - Your own themes: JSON files in ~/.nucleon/themes (Edit → Show Themes Folder in Finder). Fields: name, dark, background, foreground, keyword, type, string, number, comment, function, constant, property as colors like #282C34.
        """),

        HelpTopic(id: "settings", symbol: "gearshape", titleDE: "Einstellungen", titleEN: "Settings", bodyDE: """
        # Einstellungen

        Öffnen mit ⌘, . Die Namen und Vorgaben folgen Atom.

        **Allgemein:** Sprache (System, Deutsch, English), Farbschema, ignorierte Namen im Dateibaum, Ordner vor Dateien, Zahl der zuletzt geöffneten Projekte, Standard-Kodierung, Format der Positionsanzeige (%L Zeile, %C Spalte).

        **Editor:** Schriftfamilie und -größe, Zeilenhöhe, Tab-Länge und Tab-Typ (automatisch, Leerzeichen, Tabulatoren), Einrückung bei neuer Zeile, Zeilenumbruch (auch bei der bevorzugten Zeilenlänge), Hilfslinie bei Spalte 80, Unsichtbare Zeichen, Zeilennummern, Git-Änderungen, Klammer-Hervorhebung und -Automatik, Rechtschreibprüfung.

        **Speichern:** Automatisch sichern, Leerzeichen am Zeilenende entfernen (mit Markdown-Ausnahme), Zeilenumbruch am Dateiende sicherstellen.

        „Auf Standardwerte zurücksetzen“ stellt alles wieder her, außer der Sprache.
        """, bodyEN: """
        # Settings

        Open with ⌘, . Names and defaults follow Atom.

        **General:** Language (System, Deutsch, English), color theme, ignored names in the file tree, folders before files, number of recent projects, default encoding, format of the position display (%L line, %C column).

        **Editor:** Font family and size, line height, tab length and tab type (automatic, spaces, tabs), indentation on new lines, soft wrap (also at the preferred line length), page guide at column 80, invisible characters, line numbers, Git changes, bracket highlighting and automation, spell checking.

        **Saving:** Save automatically, remove trailing whitespace (with a Markdown exception), ensure a single newline at the end of the file.

        “Reset to Defaults” restores everything except the language.
        """),

        HelpTopic(id: "compare", symbol: "arrow.left.arrow.right", titleDE: "Vergleichen, Kodierung, Sicherheit", titleEN: "Compare, Encoding, Safety", bodyDE: """
        # Vergleichen, Kodierung, Sicherheit

        - **Vergleichen:** Datei → „Mit gesicherter Fassung vergleichen“ zeigt, was sich seit dem letzten Speichern geändert hat. „Mit Datei vergleichen …“ vergleicht mit einer anderen Datei. Grün ist neu, Rot ist weg.
        - **Kodierung:** Das Menü in der Statusleiste lädt eine Datei mit anderer Kodierung neu (wenn Umlaute falsch aussehen) oder legt fest, wie sie gespeichert wird.
        - **Zeilenende:** LF (Unix, macOS) oder CRLF (Windows) in der Statusleiste umstellen.
        - **Schließen ohne Verlust:** Bei ungesicherten Änderungen fragen Fenster, Tab und Beenden nach.
        - **Wiederherstellung:** Ungesicherter Text wird laufend im Hintergrund abgelegt und nach einem Absturz angeboten. Nach „Nicht sichern“ oder normalem Beenden wird er gelöscht.
        - **Große Dateien:** Dateien über 200 MB öffnet Nucleon nicht.
        """, bodyEN: """
        # Compare, Encoding, Safety

        - **Compare:** File → “Compare with Saved Version” shows what changed since the last save. “Compare with File…” compares with another file. Green is new, red is gone.
        - **Encoding:** The menu in the status bar reloads a file with another encoding (when umlauts look wrong) or sets how it is saved.
        - **Line endings:** Switch between LF (Unix, macOS) and CRLF (Windows) in the status bar.
        - **Closing without loss:** With unsaved changes, windows, tabs and quitting ask first.
        - **Recovery:** Unsaved text is stored in the background and offered after a crash. After “Don’t Save” or a normal quit it is deleted.
        - **Large files:** Nucleon does not open files over 200 MB.
        """),

        HelpTopic(id: "shortcuts", symbol: "command", titleDE: "Tastenkürzel", titleEN: "Keyboard Shortcuts", bodyDE: """
        # Tastenkürzel

        **Datei**
        - ⌘N Neue Datei · ⇧⌘N Neues Fenster · ⌘O Öffnen · ⇧⌘O Ordner öffnen
        - ⌘S Speichern · ⇧⌘S Speichern unter · ⌥⌘S Alle sichern
        - ⌘W Tab schließen · ⇧⌘W Fenster schließen · ⇧⌘T Zuletzt geschlossenes öffnen

        **Bearbeiten**
        - ⌥⌘C Kommentar umschalten · ⌘] Einrücken · ⌘[ Ausrücken
        - ⌃⌘↑ ↓ Zeile verschieben · ⇧⌘D Duplizieren · ⌃⇧K Zeile löschen · ⌘J Zeilen verbinden
        - ⌥⎋ Wort vervollständigen · ⌃⇧S Snippet einfügen

        **Auswahl**
        - ⌘D Nächstes Vorkommen · ⌥⌘A Alle Vorkommen · ⌃⌥⌘↑ ↓ Cursor darüber/darunter
        - ⇧⌘L In Zeilen teilen · ⌘L Zeile auswählen

        **Suchen und Gehen**
        - ⌘F Suchen · ⌥⌘F Ersetzen · ⇧⌘F In Projekt suchen · ⌘G ⇧⌘G Nächster/Vorheriger Treffer · ⌘E Auswahl als Suchbegriff
        - ⌃G Gehe zu Zeile · ⌘R Gehe zu Symbol · ⌘P Datei öffnen · ⇧⌘P Befehlspalette

        **Darstellung**
        - ⌥⌘I Inspektor · ⌃⇧M Markdown-Vorschau · ⌘+ ⌘− ⌘0 Schriftgröße
        - ⌥⌘← → ↑ ↓ Bereich teilen · ⌃⌥→ ⌃⌥← Nächster/Vorheriger Bereich
        - ⌃⌥↑ Falten · ⌃⌥↓ Auffalten · mit ⇧ alle
        """, bodyEN: """
        # Keyboard Shortcuts

        **File**
        - ⌘N New File · ⇧⌘N New Window · ⌘O Open · ⇧⌘O Open Folder
        - ⌘S Save · ⇧⌘S Save As · ⌥⌘S Save All
        - ⌘W Close Tab · ⇧⌘W Close Window · ⇧⌘T Reopen Last Closed

        **Edit**
        - ⌥⌘C Toggle Comment · ⌘] Indent · ⌘[ Outdent
        - ⌃⌘↑ ↓ Move Line · ⇧⌘D Duplicate · ⌃⇧K Delete Line · ⌘J Join Lines
        - ⌥⎋ Complete Word · ⌃⇧S Insert Snippet

        **Selection**
        - ⌘D Next Occurrence · ⌥⌘A All Occurrences · ⌃⌥⌘↑ ↓ Cursor Above/Below
        - ⇧⌘L Split into Lines · ⌘L Select Line

        **Find and Go**
        - ⌘F Find · ⌥⌘F Replace · ⇧⌘F Find in Project · ⌘G ⇧⌘G Next/Previous Match · ⌘E Use Selection for Find
        - ⌃G Go to Line · ⌘R Go to Symbol · ⌘P Open File · ⇧⌘P Command Palette

        **View**
        - ⌥⌘I Inspector · ⌃⇧M Markdown Preview · ⌘+ ⌘− ⌘0 Font Size
        - ⌥⌘← → ↑ ↓ Split Pane · ⌃⌥→ ⌃⌥← Next/Previous Pane
        - ⌃⌥↑ Fold · ⌃⌥↓ Unfold · with ⇧ for all
        """),
    ]
}
