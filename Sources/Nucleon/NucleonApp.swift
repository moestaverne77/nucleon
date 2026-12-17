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
        Workspace.shared.openItems(urls)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct NucleonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var workspace = Workspace.shared

    var body: some Scene {
        WindowGroup("Nucleon") {
            ContentView()
                .environment(workspace)
                .frame(minWidth: 720, minHeight: 440)
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultSize(width: 1100, height: 700)
        .commands { NucleonCommands(workspace: workspace) }

        Settings {
            SettingsView()
        }
    }
}

/// Menüstruktur nach Atoms `menus/darwin.cson`, auf macOS-Konventionen abgebildet.
/// Nicht übernommen: Panes teilen, Packages, Folding, Mehrfachauswahl, Developer-Menü (keine Entsprechung).
struct NucleonCommands: Commands {
    let workspace: Workspace
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true

    private var commentPrefix: String? {
        let ext = workspace.active?.url?.pathExtension ?? ""
        return SyntaxHighlighter.syntax(forExtension: ext)?.lineComment
    }

    var body: some Commands {
        // MARK: Datei
        CommandGroup(replacing: .newItem) {
            Button("Neue Datei") { workspace.newFile() }
                .keyboardShortcut("n")
            Button("Öffnen …") { workspace.openDialog() }
                .keyboardShortcut("o")
            Button("Ordner öffnen …") { workspace.chooseFolder() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            Menu("Projekt erneut öffnen") {
                ForEach(workspace.recentFolders, id: \.self) { url in
                    Button(url.lastPathComponent) { workspace.openFolder(url) }
                }
                if !workspace.recentFolders.isEmpty { Divider() }
                Button("Projektverlauf löschen") { workspace.clearRecentFolders() }
                    .disabled(workspace.recentFolders.isEmpty)
            }
            Button("Zuletzt geschlossenes Objekt öffnen") { workspace.reopenLastItem() }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(!workspace.canReopenLastItem)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Speichern") { workspace.saveActive() }
                .keyboardShortcut("s")
                .disabled(workspace.active == nil)
            Button("Speichern unter …") { workspace.saveActiveAs() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(workspace.active == nil)
            Button("Alle sichern") { workspace.saveAll() }
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!workspace.documents.contains { $0.isDirty })
            Divider()
            Button("Tab schließen") {
                if workspace.active != nil { workspace.closeActive() }
                else { NSApp.keyWindow?.performClose(nil) }
            }
            .keyboardShortcut("w")
            Button("Fenster schließen") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }

        // MARK: Bearbeiten (Undo, Redo, Ausschneiden, Kopieren, Einsetzen liefert das System)
        CommandGroup(after: .pasteboard) {
            Button("Pfad kopieren") { EditorActions.copyPath(workspace.active?.url) }
                .disabled(workspace.active?.url == nil)
            Divider()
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
            Button(workspace.showsInspector ? "Inspektor ausblenden" : "Inspektor einblenden") {
                workspace.showsInspector.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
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
            Divider()
            Button("Nächster Treffer") { EditorActions.find(.nextMatch) }
                .keyboardShortcut("g")
            Button("Vorheriger Treffer") { EditorActions.find(.previousMatch) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            Button("Auswahl für Suche verwenden") { EditorActions.find(.setSearchString) }
                .keyboardShortcut("e")
            Divider()
            Button("Gehe zu Zeile …") { workspace.palette = .line }
                .keyboardShortcut("g", modifiers: .control)
            Button("Datei öffnen …") { workspace.palette = .files }
                .keyboardShortcut("p")
            Button("Befehlspalette …") { workspace.palette = .commands }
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
