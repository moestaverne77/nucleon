import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var launched = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        LegacyMigration.runOnce()
        installOpenHandler()
    }

    /// SwiftUI reicht bei mehreren gleichzeitig geöffneten Dateien nur die erste weiter. Deshalb nehmen wir das
    /// Apple-Event „Dokumente öffnen“ selbst an und bekommen so alle Dateien auf einmal.
    private func installOpenHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleOpenDocuments(_:withReply:)),
            forEventClass: AEEventClass(kCoreEventClass), andEventID: AEEventID(kAEOpenDocuments))
    }

    @objc private func handleOpenDocuments(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let list = event.paramDescriptor(forKeyword: keyDirectObject) else { return }
        var urls: [URL] = []
        if list.numberOfItems > 0 {
            for index in 1...list.numberOfItems {
                if let url = list.atIndex(index)?.fileURLValue { urls.append(url) }
            }
        } else if let url = list.fileURLValue {
            urls.append(url)
        }
        guard !urls.isEmpty else { return }
        DispatchQueue.main.async { self.route(urls) }
    }

    private func route(_ urls: [URL]) {
        if let workspace = Workspace.frontmost {
            workspace.openItems(urls)
            return
        }
        Workspace.pendingURLs.append(contentsOf: urls)       // das neue Fenster holt sie ab
        // App läuft schon, aber ohne Fenster: eines aufmachen.
        if launched, !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
            NSApp.sendAction(Selector(("newWindowForTab:")), to: nil, from: nil)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installOpenHandler()
        launched = true
        // Nötig, wenn die App per `swift run` ohne App-Bundle gestartet wird.
        NSApp.setActivationPolicy(.regular)
        // Als gebaute App liefert der Asset-Katalog das Icon; nur ohne Bundle (swift run) zeichnen wir es selbst.
        if !Bundle.main.bundlePath.hasSuffix(".app") { NSApp.applicationIconImage = AppIcon.image() }
        NSApp.activate(ignoringOtherApps: true)
        Theme.applyAppearance()
    }

    /// Finder „Öffnen mit“, Drop auf das Dock-Icon, `open -a Nucleon datei`.
    func application(_ application: NSApplication, open urls: [URL]) { route(urls) }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Beenden mit ungesicherten Änderungen.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let workspaces = Workspace.registry.allObjects
        let dirty = workspaces.flatMap { $0.documents }.filter { $0.isDirty }
        guard !dirty.isEmpty else { Recovery.discardAll(); return .terminateNow }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = dirty.count == 1
            ? L("„%@“ hat ungesicherte Änderungen.", dirty[0].name)
            : L("%d Dokumente haben ungesicherte Änderungen.", dirty.count)
        alert.informativeText = L("Möchtest du sie sichern, bevor Nucleon beendet wird?")
        alert.addButton(withTitle: L("Sichern"))
        alert.addButton(withTitle: L("Nicht sichern"))
        alert.addButton(withTitle: L("Abbrechen"))
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            workspaces.forEach { $0.saveAll() }
            if workspaces.flatMap({ $0.documents }).contains(where: { $0.isDirty }) { return .terminateCancel }
            Recovery.discardAll()
            return .terminateNow
        case .alertSecondButtonReturn:
            Recovery.discardAll()
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}

@main
struct NucleonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() { Prefs.register() }

    var body: some Scene {
        WindowGroup("Nucleon", id: "main") {
            ContentView()
                .frame(minWidth: 720, minHeight: 440)
                // Dateien vom Dock-Symbol oder per „Öffnen mit“ kommen in einem vorhandenen Fenster an,
                // statt ein neues leeres Fenster aufzumachen.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        }
        .defaultSize(width: 1100, height: 700)
        .commands { NucleonCommands() }

        Window(L("Nucleon Hilfe"), id: "help") {
            HelpView()
        }
        .defaultSize(width: 900, height: 620)

        Window(L("Nucleon unterstützen"), id: "support") {
            SupportView()
        }
        .windowResizability(.contentSize)

        Window(L("Lizenzen"), id: "licenses") {
            LicensesView()
        }
        .defaultSize(width: 720, height: 560)

        Settings {
            SettingsView()
        }
    }
}

/// Menüstruktur nach Atoms `menus/darwin.cson`, auf macOS-Konventionen abgebildet.
/// Nicht übernommen: Packages, Folding, Developer-Menü und Konfigurationsdateien (keine Entsprechung).
struct NucleonCommands: Commands {
    @FocusedValue(Workspace.self) private var focusedWorkspace: Workspace?
    @Environment(\.openWindow) private var openWindow
    @AppStorage("editorFontSize") private var fontSize = 14.0
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("editorShowInvisibles") private var showInvisibles = false
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("wrapGuideColumn") private var guideColumn = 80
    @AppStorage("editorPreferredLineLength") private var preferredLength = 80
    @AppStorage("editorTabLength") private var tabLength = 2

    /// Das Fenster mit Fokus, sonst das zuletzt aktive.
    private var workspace: Workspace? { focusedWorkspace ?? Workspace.frontmost }

    private func run(_ action: (Workspace) -> Void) {
        if let workspace { action(workspace) }
    }

    private var commentPrefix: String? {
        let ext = workspace?.active?.syntaxExtension ?? ""
        return SyntaxHighlighter.syntax(forExtension: ext)?.lineComment
    }

    var body: some Commands {
        // MARK: Datei
        CommandGroup(replacing: .newItem) {
            Button(L("Neues Fenster")) { openWindow(id: "main") }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button(L("Neue Datei")) { run { $0.newFile() } }
                .keyboardShortcut("n")
            Button(L("Öffnen …")) { run { $0.openDialog() } }
                .keyboardShortcut("o")
            Button(L("Ordner öffnen …")) { run { $0.chooseFolder() } }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            Menu(L("Projekt erneut öffnen")) {
                ForEach(workspace?.recentFolders ?? [], id: \.self) { url in
                    Button(url.lastPathComponent) { run { $0.openFolder(url) } }
                }
                if !(workspace?.recentFolders.isEmpty ?? true) { Divider() }
                Button(L("Projektverlauf löschen")) { run { $0.clearRecentFolders() } }
                    .disabled(workspace?.recentFolders.isEmpty ?? true)
            }
            Button(L("Zuletzt geschlossenes Objekt öffnen")) { run { $0.reopenLastItem() } }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(!(workspace?.canReopenLastItem ?? false))
        }
        CommandGroup(replacing: .saveItem) {
            Button(L("Speichern")) { run { $0.saveActive() } }
                .keyboardShortcut("s")
                .disabled(workspace?.active == nil)
            Button(L("Speichern unter …")) { run { $0.saveActiveAs() } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(workspace?.active == nil)
            Button(L("Alle sichern")) { run { $0.saveAll() } }
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!(workspace?.documents.contains { $0.isDirty } ?? false))
            Divider()
            Button(L("Mit gesicherter Fassung vergleichen")) { run { $0.compareWithSaved() } }
                .disabled(workspace?.active?.url == nil)
            Button(L("Mit Datei vergleichen …")) { run { $0.compareWithFile() } }
                .disabled(workspace?.active == nil)
            Divider()
            Button(L("Tab schließen")) {
                if let ws = workspace, ws.active != nil { ws.closeActive() }
                else { NSApp.keyWindow?.performClose(nil) }
            }
            .keyboardShortcut("w")
            Button(L("Bereich schließen")) { run { $0.closePane() } }
                .disabled(!(workspace?.hasMultiplePanes ?? false))
            Button(L("Fenster schließen")) { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }

        // MARK: Bearbeiten (Undo, Redo, Ausschneiden, Kopieren, Einsetzen liefert das System)
        CommandGroup(after: .pasteboard) {
            Button(L("Pfad kopieren")) { EditorActions.copyPath(workspace?.active?.url) }
                .disabled(workspace?.active?.url == nil)
            Button(L("Auf GitHub öffnen")) { run { $0.openOnGitHub(copyOnly: false) } }
                .disabled(workspace?.active?.url == nil)
            Button(L("GitHub-Link kopieren")) { run { $0.openOnGitHub(copyOnly: true) } }
                .disabled(workspace?.active?.url == nil)
            Divider()
            Button(L("Wort vervollständigen")) { EditorActions.send(#selector(NSResponder.complete(_:))) }
                .keyboardShortcut(.escape, modifiers: .option)
            Button(L("Kommentar umschalten")) {
                if let prefix = commentPrefix { EditorActions.toggleComment(prefix: prefix) }
            }
            .keyboardShortcut("c", modifiers: [.command, .option])
            .disabled(commentPrefix == nil)

            Divider()
            Button(L("Eigene Snippets bearbeiten …")) { run { $0.openItems([SnippetLibrary.ensureUserFile()]) } }
            Button(L("Theme-Ordner im Finder zeigen")) {
                try? FileManager.default.createDirectory(at: Theme.directory, withIntermediateDirectories: true)
                NSWorkspace.shared.open(Theme.directory)
            }
            Divider()
            Menu(L("Zeilen")) {
                Button(L("Einrücken")) { EditorActions.send(#selector(NSResponder.insertTab(_:))) }
                    .keyboardShortcut("]")
                Button(L("Ausrücken")) { EditorActions.send(#selector(NSResponder.insertBacktab(_:))) }
                    .keyboardShortcut("[")
                Divider()
                Button(L("Zeile nach oben")) { EditorActions.moveLines(up: true) }
                    .keyboardShortcut(.upArrow, modifiers: [.control, .command])
                Button(L("Zeile nach unten")) { EditorActions.moveLines(up: false) }
                    .keyboardShortcut(.downArrow, modifiers: [.control, .command])
                Button(L("Zeilen duplizieren")) { EditorActions.duplicateLines() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Button(L("Zeile löschen")) { EditorActions.deleteLines() }
                    .keyboardShortcut("k", modifiers: [.control, .shift])
                Button(L("Zeilen verbinden")) { EditorActions.joinLines() }
                    .keyboardShortcut("j")
            }
            Button(L("Snippet einfügen …")) { run { $0.palette = .snippets } }
                .keyboardShortcut("s", modifiers: [.control, .shift])
                .disabled(workspace?.active == nil)
            Menu(L("Text")) {
                Menu(L("Zeilen sortieren")) {
                    Button(L("Aufsteigend")) { EditorActions.transformText { TextTools.sortLines($0) } }
                    Button(L("Absteigend")) { EditorActions.transformText { TextTools.sortLines($0, descending: true) } }
                    Button(L("Reihenfolge umkehren")) { EditorActions.transformText { TextTools.reverseLines($0) } }
                }
                Button(L("Doppelte Zeilen entfernen")) { EditorActions.transformText { TextTools.uniqueLines($0) } }
                Button(L("Leerzeilen entfernen")) { EditorActions.transformText { TextTools.removeBlankLines($0) } }
                Button(L("Zeilen nummerieren")) { EditorActions.transformText { TextTools.numberLines($0) } }
                Button(L("Text umbrechen")) { EditorActions.transformText { TextTools.wrap($0, width: preferredLength) } }
                Divider()
                Button(L("Tabs in Leerzeichen")) { EditorActions.transformText { TextTools.tabsToSpaces($0, tabLength: tabLength) } }
                Button(L("Einrückung in Tabs")) { EditorActions.transformText { TextTools.leadingSpacesToTabs($0, tabLength: tabLength) } }
                Divider()
                Button(L("Gerade Anführungszeichen")) { EditorActions.transformText { TextTools.straightenQuotes($0) } }
                Button(L("Typografische Anführungszeichen")) {
                    EditorActions.transformText { TextTools.curlyQuotes($0, english: Localizer.shared.isEnglish) }
                }
                Button(L("Erste Buchstaben groß")) { EditorActions.transformText { TextTools.titleCase($0) } }
                Divider()
                Button(L("Großbuchstaben")) { EditorActions.transformSelection { $0.uppercased() } }
                Button(L("Kleinbuchstaben")) { EditorActions.transformSelection { $0.lowercased() } }
                Divider()
                Button(L("Zeichen vertauschen")) { EditorActions.send(#selector(NSResponder.transpose(_:))) }
            }
        }
        // Die Suche steht im eigenen Menü „Suchen“.
        CommandGroup(replacing: .textEditing) {}

        // MARK: Darstellung
        CommandGroup(after: .sidebar) {
            Button((workspace?.showsInspector ?? false) ? "Inspektor ausblenden" : "Inspektor einblenden") {
                run { $0.showsInspector.toggle() }
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
            Button(L("Markdown-Vorschau")) { run { $0.toggleMarkdownPreview() } }
                .keyboardShortcut("m", modifiers: [.control, .shift])
                .disabled(workspace?.active == nil)
            Menu(L("Bereiche")) {
                // Tab wandert in den neuen Bereich (bei nur einem Tab: Kopie).
                Button(L("Nach oben teilen")) { run { $0.split(.up) } }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                Button(L("Nach unten teilen")) { run { $0.split(.down) } }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                Button(L("Nach links teilen")) { run { $0.split(.left) } }
                    .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                Button(L("Nach rechts teilen")) { run { $0.split(.right) } }
                    .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                Menu(L("Teilen und Kopieren")) {
                    Button(L("Nach oben")) { run { $0.split(.up, move: false) } }
                    Button(L("Nach unten")) { run { $0.split(.down, move: false) } }
                    Button(L("Nach links")) { run { $0.split(.left, move: false) } }
                    Button(L("Nach rechts")) { run { $0.split(.right, move: false) } }
                }
                Divider()
                Button(L("Nächster Bereich")) { run { $0.focusPane(offset: 1) } }
                    .keyboardShortcut(.rightArrow, modifiers: [.control, .option])
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
                Button(L("Vorheriger Bereich")) { run { $0.focusPane(offset: -1) } }
                    .keyboardShortcut(.leftArrow, modifiers: [.control, .option])
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
                Divider()
                Button(L("Bereich schließen")) { run { $0.closePane() } }
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
            }
            Menu(L("Faltung")) {
                Button(L("Falten")) { EditorActions.folding { $0.foldAtCaret() } }
                    .keyboardShortcut(.upArrow, modifiers: [.control, .option])
                Button(L("Auffalten")) { EditorActions.folding { $0.unfoldAtCaret() } }
                    .keyboardShortcut(.downArrow, modifiers: [.control, .option])
                Button(L("Alle falten")) { EditorActions.folding { $0.foldAll() } }
                    .keyboardShortcut(.upArrow, modifiers: [.control, .option, .shift])
                Button(L("Alle auffalten")) { EditorActions.folding { $0.unfoldAll() } }
                    .keyboardShortcut(.downArrow, modifiers: [.control, .option, .shift])
                Divider()
                ForEach(1...4, id: \.self) { level in
                    Button(L("Ebene %d falten", level)) { EditorActions.folding { $0.fold(level: level) } }
                }
            }
            Divider()
            Button(L("Schrift vergrößern")) { fontSize = min(fontSize + 1, 32) }
                .keyboardShortcut("+")
            Button(L("Schrift verkleinern")) { fontSize = max(fontSize - 1, 9) }
                .keyboardShortcut("-")
            Button(L("Schriftgröße zurücksetzen")) { fontSize = 14 }
                .keyboardShortcut("0")
            Divider()
            Toggle(L("Zeilen umbrechen"), isOn: $wrapLines)
            Toggle(L("Zeilennummern anzeigen"), isOn: $showLineNumbers)
            Toggle(L("Unsichtbare Zeichen anzeigen"), isOn: $showInvisibles)
            Toggle(L("Hilfslinie anzeigen"), isOn: Binding(get: { guideColumn > 0 }, set: { guideColumn = $0 ? 80 : 0 }))
        }

        // MARK: Auswahl
        CommandMenu(L("Auswahl")) {
            Button(L("Nächstes Vorkommen auswählen")) { EditorActions.selectNextOccurrence() }
                .keyboardShortcut("d")
            Button(L("Alle Vorkommen auswählen")) { EditorActions.selectAllOccurrences() }
                .keyboardShortcut("a", modifiers: [.command, .option])
            Button(L("Auswahl darüber hinzufügen")) { EditorActions.addSelection(above: true) }
                .keyboardShortcut(.upArrow, modifiers: [.control, .option, .command])
            Button(L("Auswahl darunter hinzufügen")) { EditorActions.addSelection(above: false) }
                .keyboardShortcut(.downArrow, modifiers: [.control, .option, .command])
            Button(L("Einzelne Auswahl")) { EditorActions.consolidateSelections() }
            Button(L("Auswahl in Zeilen teilen")) { EditorActions.splitSelectionIntoLines() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Divider()
            Button(L("Zeile auswählen")) { EditorActions.send(#selector(NSResponder.selectLine(_:))) }
                .keyboardShortcut("l")
            Button(L("Wort auswählen")) { EditorActions.send(#selector(NSResponder.selectWord(_:))) }
            Divider()
            Button(L("Bis Dokumentanfang auswählen")) {
                EditorActions.send(#selector(NSResponder.moveToBeginningOfDocumentAndModifySelection(_:)))
            }
            Button(L("Bis Dokumentende auswählen")) {
                EditorActions.send(#selector(NSResponder.moveToEndOfDocumentAndModifySelection(_:)))
            }
            Divider()
            Button(L("Bis Zeilenanfang auswählen")) {
                EditorActions.send(#selector(NSResponder.moveToBeginningOfLineAndModifySelection(_:)))
            }
            Button(L("Bis Zeilenende auswählen")) {
                EditorActions.send(#selector(NSResponder.moveToEndOfLineAndModifySelection(_:)))
            }
            Button(L("Bis Wortanfang auswählen")) {
                EditorActions.send(#selector(NSResponder.moveWordLeftAndModifySelection(_:)))
            }
            Button(L("Bis Wortende auswählen")) {
                EditorActions.send(#selector(NSResponder.moveWordRightAndModifySelection(_:)))
            }
        }

        // MARK: Suchen
        CommandMenu(L("Suchen")) {
            // ⌘F zeigt Suchen und Ersetzen sofort zusammen: Suchfeld, darunter das Ersetzen-Feld.
            Button(L("Suchen …")) { EditorActions.find(.showReplaceInterface) }
                .keyboardShortcut("f")
            Button(L("Suchen und Ersetzen …")) { EditorActions.find(.showReplaceInterface) }
                .keyboardShortcut("f", modifiers: [.command, .option])
            Button(L("In Projekt suchen …")) { run { $0.palette = .projectSearch } }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button(L("Nächster Treffer")) { EditorActions.find(.nextMatch) }
                .keyboardShortcut("g")
            Button(L("Vorheriger Treffer")) { EditorActions.find(.previousMatch) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            Button(L("Auswahl für Suche verwenden")) { EditorActions.find(.setSearchString) }
                .keyboardShortcut("e")
            Divider()
            Button(L("Gehe zu Zeile …")) { run { $0.palette = .line } }
                .keyboardShortcut("g", modifiers: .control)
            Button(L("Gehe zu Symbol …")) { run { $0.palette = .symbols } }
                .keyboardShortcut("r")
            Button(L("Datei öffnen …")) { run { $0.palette = .files } }
                .keyboardShortcut("p")
            Button(L("Befehlspalette …")) { run { $0.palette = .commands } }
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }

        // MARK: Hilfe
        CommandGroup(replacing: .help) {
            Button(L("Nucleon Hilfe")) { openWindow(id: "help") }
                .keyboardShortcut("?", modifiers: .command)
            Divider()
            Button(L("Nucleon auf GitHub")) { open("https://github.com/moestaverne77/nucleon") }
            Button(L("Problem melden …")) { open("https://github.com/moestaverne77/nucleon/issues/new") }
            Divider()
            Button(L("Nucleon unterstützen …")) { openWindow(id: "support") }
            Button(L("Lizenzen und Danksagung …")) { openWindow(id: "licenses") }
        }
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
