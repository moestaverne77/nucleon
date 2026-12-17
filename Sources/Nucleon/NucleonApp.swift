import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Nötig, wenn die App per `swift run` ohne App-Bundle gestartet wird.
        NSApp.setActivationPolicy(.regular)
        // Als gebaute App liefert der Asset-Katalog das Icon; nur ohne Bundle (swift run) zeichnen wir es selbst.
        if !Bundle.main.bundlePath.hasSuffix(".app") { NSApp.applicationIconImage = AppIcon.image() }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Finder „Öffnen mit“, Drop auf das Dock-Icon, `open -a Nucleon datei`.
    func application(_ application: NSApplication, open urls: [URL]) {
        if let workspace = Workspace.frontmost {
            workspace.openItems(urls)
        } else {
            Workspace.pendingURLs.append(contentsOf: urls)   // Fenster erscheint gleich und holt sie ab
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Beenden mit ungesicherten Änderungen.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let workspaces = Workspace.registry.allObjects
        let dirty = workspaces.flatMap { $0.documents }.filter { $0.isDirty }
        guard !dirty.isEmpty else { return .terminateNow }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = dirty.count == 1
            ? "„\(dirty[0].name)“ hat ungesicherte Änderungen."
            : "\(dirty.count) Dokumente haben ungesicherte Änderungen."
        alert.informativeText = "Möchtest du sie sichern, bevor Nucleon beendet wird?"
        alert.addButton(withTitle: "Sichern")
        alert.addButton(withTitle: "Nicht sichern")
        alert.addButton(withTitle: "Abbrechen")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            workspaces.forEach { $0.saveAll() }
            return workspaces.flatMap { $0.documents }.contains { $0.isDirty } ? .terminateCancel : .terminateNow
        case .alertSecondButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}

@main
struct NucleonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Nucleon", id: "main") {
            ContentView()
                .frame(minWidth: 720, minHeight: 440)
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultSize(width: 1100, height: 700)
        .commands { NucleonCommands() }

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
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true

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
            Button("Neues Fenster") { openWindow(id: "main") }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Neue Datei") { run { $0.newFile() } }
                .keyboardShortcut("n")
            Button("Öffnen …") { run { $0.openDialog() } }
                .keyboardShortcut("o")
            Button("Ordner öffnen …") { run { $0.chooseFolder() } }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            Menu("Projekt erneut öffnen") {
                ForEach(workspace?.recentFolders ?? [], id: \.self) { url in
                    Button(url.lastPathComponent) { run { $0.openFolder(url) } }
                }
                if !(workspace?.recentFolders.isEmpty ?? true) { Divider() }
                Button("Projektverlauf löschen") { run { $0.clearRecentFolders() } }
                    .disabled(workspace?.recentFolders.isEmpty ?? true)
            }
            Button("Zuletzt geschlossenes Objekt öffnen") { run { $0.reopenLastItem() } }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(!(workspace?.canReopenLastItem ?? false))
        }
        CommandGroup(replacing: .saveItem) {
            Button("Speichern") { run { $0.saveActive() } }
                .keyboardShortcut("s")
                .disabled(workspace?.active == nil)
            Button("Speichern unter …") { run { $0.saveActiveAs() } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(workspace?.active == nil)
            Button("Alle sichern") { run { $0.saveAll() } }
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!(workspace?.documents.contains { $0.isDirty } ?? false))
            Divider()
            Button("Tab schließen") {
                if let ws = workspace, ws.active != nil { ws.closeActive() }
                else { NSApp.keyWindow?.performClose(nil) }
            }
            .keyboardShortcut("w")
            Button("Bereich schließen") { run { $0.closePane() } }
                .disabled(!(workspace?.hasMultiplePanes ?? false))
            Button("Fenster schließen") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }

        // MARK: Bearbeiten (Undo, Redo, Ausschneiden, Kopieren, Einsetzen liefert das System)
        CommandGroup(after: .pasteboard) {
            Button("Pfad kopieren") { EditorActions.copyPath(workspace?.active?.url) }
                .disabled(workspace?.active?.url == nil)
            Button("Auf GitHub öffnen") { run { $0.openOnGitHub(copyOnly: false) } }
                .disabled(workspace?.active?.url == nil)
            Button("GitHub-Link kopieren") { run { $0.openOnGitHub(copyOnly: true) } }
                .disabled(workspace?.active?.url == nil)
            Divider()
            Button("Wort vervollständigen") { EditorActions.send(#selector(NSResponder.complete(_:))) }
                .keyboardShortcut(.escape, modifiers: .option)
            Button("Kommentar umschalten") {
                if let prefix = commentPrefix { EditorActions.toggleComment(prefix: prefix) }
            }
            .keyboardShortcut("/")
            .disabled(commentPrefix == nil)

            Menu("Zeilen") {
                Button("Einrücken") { EditorActions.send(#selector(NSResponder.insertTab(_:))) }
                    .keyboardShortcut("]")
                Button("Ausrücken") { EditorActions.send(#selector(NSResponder.insertBacktab(_:))) }
                    .keyboardShortcut("[")
                Divider()
                Button("Zeile nach oben") { EditorActions.moveLines(up: true) }
                    .keyboardShortcut(.upArrow, modifiers: [.control, .command])
                Button("Zeile nach unten") { EditorActions.moveLines(up: false) }
                    .keyboardShortcut(.downArrow, modifiers: [.control, .command])
                Button("Zeilen duplizieren") { EditorActions.duplicateLines() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Button("Zeile löschen") { EditorActions.deleteLines() }
                    .keyboardShortcut("k", modifiers: [.control, .shift])
                Button("Zeilen verbinden") { EditorActions.joinLines() }
                    .keyboardShortcut("j")
            }
            Menu("Text") {
                Button("Großbuchstaben") { EditorActions.transformSelection { $0.uppercased() } }
                Button("Kleinbuchstaben") { EditorActions.transformSelection { $0.lowercased() } }
                Divider()
                Button("Zeichen vertauschen") { EditorActions.send(#selector(NSResponder.transpose(_:))) }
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
            Button("Markdown-Vorschau") { run { $0.toggleMarkdownPreview() } }
                .keyboardShortcut("m", modifiers: [.control, .shift])
                .disabled(workspace?.active == nil)
            Menu("Bereiche") {
                // Tab wandert in den neuen Bereich (bei nur einem Tab: Kopie).
                Button("Nach oben teilen") { run { $0.split(.up) } }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                Button("Nach unten teilen") { run { $0.split(.down) } }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                Button("Nach links teilen") { run { $0.split(.left) } }
                    .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                Button("Nach rechts teilen") { run { $0.split(.right) } }
                    .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                Menu("Teilen und Kopieren") {
                    Button("Nach oben") { run { $0.split(.up, move: false) } }
                    Button("Nach unten") { run { $0.split(.down, move: false) } }
                    Button("Nach links") { run { $0.split(.left, move: false) } }
                    Button("Nach rechts") { run { $0.split(.right, move: false) } }
                }
                Divider()
                Button("Nächster Bereich") { run { $0.focusPane(offset: 1) } }
                    .keyboardShortcut("]", modifiers: [.command, .option])
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
                Button("Vorheriger Bereich") { run { $0.focusPane(offset: -1) } }
                    .keyboardShortcut("[", modifiers: [.command, .option])
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
                Divider()
                Button("Bereich schließen") { run { $0.closePane() } }
                    .disabled(!(workspace?.hasMultiplePanes ?? false))
            }
            Divider()
            Button("Schrift vergrößern") { fontSize = min(fontSize + 1, 32) }
                .keyboardShortcut("+")
            Button("Schrift verkleinern") { fontSize = max(fontSize - 1, 9) }
                .keyboardShortcut("-")
            Button("Schriftgröße zurücksetzen") { fontSize = 13 }
                .keyboardShortcut("0")
            Divider()
            Toggle("Zeilen umbrechen", isOn: $wrapLines)
        }

        // MARK: Auswahl
        CommandMenu("Auswahl") {
            Button("Nächstes Vorkommen auswählen") { EditorActions.selectNextOccurrence() }
                .keyboardShortcut("d")
            Button("Alle Vorkommen auswählen") { EditorActions.selectAllOccurrences() }
                .keyboardShortcut("g", modifiers: [.control, .command])
            Button("Auswahl darüber hinzufügen") { EditorActions.addSelection(above: true) }
                .keyboardShortcut(.upArrow, modifiers: [.control, .shift])
            Button("Auswahl darunter hinzufügen") { EditorActions.addSelection(above: false) }
                .keyboardShortcut(.downArrow, modifiers: [.control, .shift])
            Button("Einzelne Auswahl") { EditorActions.consolidateSelections() }
            Button("Auswahl in Zeilen teilen") { EditorActions.splitSelectionIntoLines() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Divider()
            Button("Zeile auswählen") { EditorActions.send(#selector(NSResponder.selectLine(_:))) }
                .keyboardShortcut("l")
            Button("Wort auswählen") { EditorActions.send(#selector(NSResponder.selectWord(_:))) }
            Divider()
            Button("Bis Dokumentanfang auswählen") {
                EditorActions.send(#selector(NSResponder.moveToBeginningOfDocumentAndModifySelection(_:)))
            }
            Button("Bis Dokumentende auswählen") {
                EditorActions.send(#selector(NSResponder.moveToEndOfDocumentAndModifySelection(_:)))
            }
            Divider()
            Button("Bis Zeilenanfang auswählen") {
                EditorActions.send(#selector(NSResponder.moveToBeginningOfLineAndModifySelection(_:)))
            }
            Button("Bis Zeilenende auswählen") {
                EditorActions.send(#selector(NSResponder.moveToEndOfLineAndModifySelection(_:)))
            }
            Button("Bis Wortanfang auswählen") {
                EditorActions.send(#selector(NSResponder.moveWordLeftAndModifySelection(_:)))
            }
            Button("Bis Wortende auswählen") {
                EditorActions.send(#selector(NSResponder.moveWordRightAndModifySelection(_:)))
            }
        }

        // MARK: Suchen
        CommandMenu("Suchen") {
            Button("Suchen …") { EditorActions.find(.showFindInterface) }
                .keyboardShortcut("f")
            Button("Suchen und Ersetzen …") { EditorActions.find(.showReplaceInterface) }
                .keyboardShortcut("f", modifiers: [.command, .option])
            Button("In Projekt suchen …") { run { $0.palette = .projectSearch } }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button("Nächster Treffer") { EditorActions.find(.nextMatch) }
                .keyboardShortcut("g")
            Button("Vorheriger Treffer") { EditorActions.find(.previousMatch) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            Button("Auswahl für Suche verwenden") { EditorActions.find(.setSearchString) }
                .keyboardShortcut("e")
            Divider()
            Button("Gehe zu Zeile …") { run { $0.palette = .line } }
                .keyboardShortcut("g", modifiers: .control)
            Button("Gehe zu Symbol …") { run { $0.palette = .symbols } }
                .keyboardShortcut("r")
            Button("Datei öffnen …") { run { $0.palette = .files } }
                .keyboardShortcut("p")
            Button("Befehlspalette …") { run { $0.palette = .commands } }
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }

        // MARK: Hilfe
        CommandGroup(replacing: .help) {
            Button("Nucleon auf GitHub") { open("https://github.com/moestaverne77/nucleon") }
            Button("Problem melden …") { open("https://github.com/moestaverne77/nucleon/issues/new") }
        }
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
