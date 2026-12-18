import AppKit

/// Vergleich, Dokumentliste und Wiederherstellung.
extension Workspace {
    // MARK: Vergleichen (BBEdit „Compare“)

    func compareWithSaved() {
        guard let doc = active, let url = doc.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            errorMessage = L("„%@“ konnte nicht gelesen werden: %@", url.lastPathComponent, "–")
            return
        }
        let (disk, _) = Document.decode(data)
        diffRequest = DiffRequest(title: L("%@: gesicherte Fassung und aktueller Text", doc.name),
                                  oldName: L("Gesichert"), newName: L("Aktuell"), old: disk, new: doc.text)
    }

    func compareWithFile() {
        guard let doc = active else { return }
        let panel = NSOpenPanel()
        panel.message = L("Datei zum Vergleichen wählen")
        panel.allowedContentTypes = [.item]
        panel.treatsFilePackagesAsDirectories = true
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return }
        let (other, _) = Document.decode(data)
        diffRequest = DiffRequest(title: L("%@ und %@", url.lastPathComponent, doc.name),
                                  oldName: url.lastPathComponent, newName: doc.name, old: other, new: doc.text)
    }

    // MARK: Dokumentliste

    /// Macht ein Dokument aktiv und holt den Bereich, in dem es liegt, in den Vordergrund.
    func activate(_ doc: Document) {
        let pane = panes.first { $0.id == focusedPaneID && $0.documents.contains { $0.id == doc.id } }
            ?? panes.first { $0.documents.contains { $0.id == doc.id } }
        guard let pane else { return }
        pane.activeID = doc.id
        focusedPaneID = pane.id
        focusRequest = pane.id
    }

    // MARK: Wiederherstellung

    /// Nach dem Start: ungesicherter Text eines Absturzes wird angeboten (nur im ersten Fenster).
    func offerRecovery() {
        guard !Recovery.offered else { return }
        Recovery.offered = true
        let entries = Recovery.pending()
        guard !entries.isEmpty else { return }

        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = L("%d ungesicherte Dokumente wiederherstellen?", entries.count)
        alert.informativeText = L("Nucleon wurde beendet, bevor der Text gesichert war.")
        alert.addButton(withTitle: L("Wiederherstellen"))
        alert.addButton(withTitle: L("Verwerfen"))
        guard alert.runModal() == .alertFirstButtonReturn else { Recovery.discardAll(); return }

        for entry in entries {
            let doc: Document
            if let path = entry.path {
                let url = URL(fileURLWithPath: path)
                open(url)
                guard let opened = documents.first(where: { $0.url == url }) else { continue }
                doc = opened
            } else {
                newFile()
                guard let created = active else { continue }
                doc = created
            }
            doc.storage.replaceCharacters(in: NSRange(location: 0, length: doc.storage.length), with: entry.text)
            doc.isDirty = true
            doc.revision += 1
            Recovery.store(doc)
        }
        // Alte Dateien (andere Dokument-IDs) wegräumen, die neuen sind soeben geschrieben worden.
        let keep = Set(documents.map { $0.id.uuidString })
        for entry in entries where !keep.contains(entry.id) {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            try? FileManager.default.removeItem(at: base.appendingPathComponent("Nucleon/Recovery/\(entry.id).json"))
        }
    }
}
