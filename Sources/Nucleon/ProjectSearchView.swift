import SwiftUI

/// In Projekt suchen (⇧⌘F): transientes Sheet mit Feld, Optionen und Trefferliste.
struct ProjectSearchView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss

    @State private var options = SearchOptions()
    @State private var replacement = ""
    @State private var matches: [SearchMatch] = []
    @State private var isSearching = false
    @State private var status = ""
    @FocusState private var focused: Bool

    private struct Group: Identifiable {
        let url: URL
        let matches: [SearchMatch]
        var id: URL { url }
    }

    private var grouped: [Group] {
        var order: [URL] = []
        var table: [URL: [SearchMatch]] = [:]
        for m in matches {
            if table[m.url] == nil { order.append(m.url) }
            table[m.url, default: []].append(m)
        }
        return order.map { Group(url: $0, matches: table[$0] ?? []) }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    TextField(L("In Projekt suchen"), text: $options.query)
                        .textFieldStyle(.roundedBorder)
                        .focused($focused)
                        .onKeyPress(.escape) { dismiss(); return .handled }
                    Toggle("Aa", isOn: $options.caseSensitive).toggleStyle(.button).help(L("Groß-/Kleinschreibung beachten"))
                    Toggle(".*", isOn: $options.regex).toggleStyle(.button).help(L("Regulärer Ausdruck"))
                    Toggle(L("Wort"), isOn: $options.wholeWord).toggleStyle(.button).help(L("Nur ganze Wörter"))
                }
                HStack {
                    TextField(L("Ersetzen durch"), text: $replacement)
                        .textFieldStyle(.roundedBorder)
                    Button(L("Alle ersetzen")) { replaceAll() }
                        .disabled(matches.isEmpty)
                }
            }
            .padding(12)

            Divider()

            if workspace.root == nil {
                ContentUnavailableView(L("Kein Projekt"), systemImage: "folder",
                                       description: Text(L("Öffne zuerst einen Ordner (⇧⌘O).")))
            } else if matches.isEmpty {
                ContentUnavailableView(options.query.isEmpty ? L("Suchbegriff eingeben") : (isSearching ? L("Suche läuft …") : L("Keine Treffer")),
                                       systemImage: "magnifyingglass")
            } else {
                List {
                    ForEach(grouped) { group in
                        Section("\(workspace.relativePath(group.url))  ·  \(group.matches.count)") {
                            ForEach(group.matches) { match in
                                Button {
                                    dismiss()
                                    workspace.open(match.url, line: match.line)
                                } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text("\(match.line)")
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                            .frame(width: 44, alignment: .trailing)
                                        Text(match.text).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }

            Divider()
            HStack {
                Text(status.isEmpty ? summary : status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 24)
        }
        .frame(width: 720, height: 520)
        .onAppear { focused = true }
        .task(id: options) { await runSearch() }
    }

    private var summary: String {
        guard !matches.isEmpty else { return "" }
        let files = Set(matches.map(\.url)).count
        let more = matches.count >= ProjectSearch.maxMatches ? "+" : ""
        return L("%@ Treffer in %d Dateien", "\(matches.count)\(more)", files)
    }

    private func runSearch() async {
        status = ""
        guard !options.query.isEmpty else { matches = []; return }
        try? await Task.sleep(nanoseconds: 250_000_000)
        if Task.isCancelled { return }

        let files = workspace.allFiles
        let current = options
        let flag = CancelFlag()
        isSearching = true
        let found = await withTaskCancellationHandler {
            await Task.detached(priority: .userInitiated) {
                ProjectSearch.search(files: files, options: current, isCancelled: { flag.value })
            }.value
        } onCancel: {
            flag.value = true
        }
        if Task.isCancelled { return }
        matches = found
        isSearching = false
    }

    private func replaceAll() {
        let files = workspace.allFiles
        let count = matches.count
        let fileCount = Set(matches.map(\.url)).count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("%d Treffer in %d Dateien ersetzen?", count, fileCount)
        alert.informativeText = L("Die Dateien werden direkt auf der Platte geändert. Das lässt sich nicht rückgängig machen.")
        alert.addButton(withTitle: L("Ersetzen"))
        alert.addButton(withTitle: L("Abbrechen"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let dirty = Set(workspace.documents.filter(\.isDirty).compactMap(\.url))
        let result = ProjectSearch.replaceAll(files: files, options: options, replacement: replacement, skipping: dirty)
        workspace.reloadOpenDocuments(Set(result.changed))
        var message = L("%d Ersetzungen in %d Dateien.", result.count, result.changed.count)
        if result.skipped > 0 { message += " " + L("%d Dateien übersprungen (ungesicherte Änderungen oder nicht schreibbar).", result.skipped) }
        matches = []
        status = message
    }
}
