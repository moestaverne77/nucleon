import Foundation

/// Läuft Nucleon in der App-Sandbox (App-Store-Version)? Dann gelten andere Regeln für Dateizugriff und externe Programme.
/// Die DMG-Version ist nicht sandboxed und verhält sich wie bisher.
enum Sandbox {
    static let isActive = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
}

/// Übernimmt einmalig die Einstellungen der Version 1.0.0, die noch unter der alten Bundle-ID lief
/// (`io.github.moestaverne77.nucleon`). Nur in der nicht sandboxed Version möglich, in der Sandbox ist die alte Datei unerreichbar.
enum LegacyMigration {
    static func runOnce() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "migratedFromLegacyBundleID"), !Sandbox.isActive,
              let current = Bundle.main.bundleIdentifier, current != "io.github.moestaverne77.nucleon" else { return }
        defaults.set(true, forKey: "migratedFromLegacyBundleID")
        guard let old = defaults.persistentDomain(forName: "io.github.moestaverne77.nucleon") else { return }
        let own = defaults.persistentDomain(forName: current) ?? [:]
        for (key, value) in old where own[key] == nil && !key.hasPrefix("NS") && !key.hasPrefix("Apple") {
            defaults.set(value, forKey: key)
        }
    }
}
