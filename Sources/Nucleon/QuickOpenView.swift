import SwiftUI

/// Transiente Oberfläche (Sheet): Fuzzy-Finder (⌘P) und Befehlspalette (⇧⌘P).
/// Das Sheet selbst bringt das Systemmaterial mit; innen nur Feld, Trennlinie und Liste.
struct QuickOpenView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss

    @State var mode: PaletteMode
    @State private var query = ""
    @State private var selection: Int = 0
    @FocusState private var focused: Bool

    init(mode: PaletteMode) { _mode = State(initialValue: mode) }

    struct Item: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let run: () -> Void
    }

    private var items: [Item] {
        switch mode {
        case .files:
            var scored: [(Int, Item)] = []
            for url in workspace.allFiles {
                let rel = workspace.relativePath(url)
                guard let score = FuzzyMatch.score(query: query, in: rel) else { continue }
                let item = Item(id: rel, title: url.lastPathComponent, subtitle: rel) { workspace.open(url) }
                scored.append((score, item))
            }
            scored.sort { $0.0 > $1.0 }
            return scored.prefix(50).map { $0.1 }
        case .commands:
            let all: [Item] = [
                Item(id: "open", title: "Ordner öffnen …", subtitle: "⇧⌘O") { workspace.chooseFolder() },
                Item(id: "save", title: "Speichern", subtitle: "⌘S") { workspace.saveActive() },
                Item(id: "close", title: "Tab schließen", subtitle: "⌘W") { workspace.closeActive() },
                Item(id: "inspector", title: "Inspektor ein-/ausblenden", subtitle: "⌥⌘I") { workspace.showsInspector.toggle() },
                Item(id: "symbols", title: "Gehe zu Symbol …", subtitle: "⌘R") {
                    DispatchQueue.main.async { workspace.palette = .symbols }
                },
                Item(id: "preview", title: "Markdown-Vorschau ein-/ausschalten", subtitle: "⌃⇧M") { workspace.toggleMarkdownPreview() },
                Item(id: "search", title: "In Projekt suchen …", subtitle: "⇧⌘F") {
                    DispatchQueue.main.async { workspace.palette = .projectSearch }
                },
                Item(id: "splitRight", title: "Bereich rechts teilen", subtitle: "") { workspace.split(.right) },
                Item(id: "splitDown", title: "Bereich unten teilen", subtitle: "") { workspace.split(.down) },
                Item(id: "splitRightCopy", title: "Bereich rechts teilen und kopieren", subtitle: "") { workspace.split(.right, move: false) },
                Item(id: "closePane", title: "Bereich schließen", subtitle: "") { workspace.closePane() },
                Item(id: "reload", title: "Dateibaum neu laden", subtitle: "") { workspace.reloadTree() },
            ]
            return all.filter { FuzzyMatch.score(query: query, in: $0.title) != nil }
        case .projectSearch:
            return []
        case .symbols:
            guard let doc = workspace.active else { return [] }
            var list: [Item] = []
            for symbol in SymbolIndex.symbols(in: doc.text, ext: doc.syntaxExtension) {
                guard FuzzyMatch.score(query: query, in: symbol.name) != nil else { continue }
                let line = symbol.line
                list.append(Item(id: "\(line)-\(symbol.name)", title: symbol.name,
                                 subtitle: symbol.kind.isEmpty ? "Zeile \(line)" : "\(symbol.kind) · Zeile \(line)") {
                    DispatchQueue.main.async { EditorActions.goToLine(line) }
                })
            }
            return list
        case .line:
            guard let number = Int(query.trimmingCharacters(in: .whitespaces)), number > 0 else { return [] }
            return [Item(id: "line", title: "Gehe zu Zeile \(number)", subtitle: "") {
                // Das Sheet muss erst verschwinden, damit das Editorfenster wieder Key-Window ist.
                DispatchQueue.main.async { EditorActions.goToLine(number) }
            }]
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(12)
                .focused($focused)
                .onSubmit(runSelected)
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { dismiss(); return .handled }
                .accessibilityLabel(placeholder)

            Divider()

            let current = items
            if current.isEmpty {
                if mode == .line { Spacer() } else { ContentUnavailableView.search(text: query) }
            } else {
                ScrollViewReader { proxy in
                    List(Array(current.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Text(item.title)
                            Spacer()
                            Text(item.subtitle).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                        }
                        .contentShape(Rectangle())
                        .listRowBackground(index == selection ? Color.accentColor.opacity(0.25) : Color.clear)
                        .onTapGesture { selection = index; runSelected() }
                        .id(index)
                    }
                    .listStyle(.plain)
                    .onChange(of: selection) { _, new in proxy.scrollTo(new) }
                }
            }
        }
        .frame(width: 560, height: 360)
        .onAppear { focused = true }
        .onChange(of: query) { _, _ in selection = 0 }
    }

    private var placeholder: String {
        switch mode {
        case .files: return "Datei suchen"
        case .commands: return "Befehl eingeben"
        case .line: return "Zeilennummer eingeben"
        case .projectSearch: return ""
        case .symbols: return "Symbol suchen"
        }
    }

    private func move(_ delta: Int) {
        let count = items.count
        guard count > 0 else { return }
        selection = (selection + delta + count) % count
    }

    private func runSelected() {
        let current = items
        guard current.indices.contains(selection) else { return }
        let item = current[selection]
        dismiss()
        item.run()
    }
}
