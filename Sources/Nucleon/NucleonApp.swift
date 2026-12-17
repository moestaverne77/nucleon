import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Nötig, wenn die App per `swift run` ohne App-Bundle gestartet wird.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct NucleonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var workspace = Workspace()

    var body: some Scene {
        WindowGroup("Nucleon") {
            ContentView()
                .environment(workspace)
                .frame(minWidth: 720, minHeight: 440)
        }
        .defaultSize(width: 1100, height: 700)
        .commands { NucleonCommands(workspace: workspace) }

        Settings {
            SettingsView()
        }
    }
}

struct NucleonCommands: Commands {
    let workspace: Workspace

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Ordner öffnen …") { workspace.chooseFolder() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .saveItem) {
            Button("Speichern") { workspace.saveActive() }
                .keyboardShortcut("s")
                .disabled(workspace.active == nil)
            Button("Tab schließen") {
                if workspace.active != nil { workspace.closeActive() }
                else { NSApp.keyWindow?.performClose(nil) }
            }
            .keyboardShortcut("w")
        }
        CommandGroup(after: .sidebar) {
            Button(workspace.showsInspector ? "Inspektor ausblenden" : "Inspektor einblenden") {
                workspace.showsInspector.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
        }
        CommandMenu("Gehe zu") {
            Button("Datei öffnen …") { workspace.palette = .files }
                .keyboardShortcut("p")
            Button("Befehlspalette …") { workspace.palette = .commands }
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }
    }
}
