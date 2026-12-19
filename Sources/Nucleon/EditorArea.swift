import SwiftUI

/// Der Editor besitzt die Inhaltsfläche. Bereiche liegen in nativen Split-Views, Tabs sind eine flache Leiste
/// mit Haarlinie, die Statusleiste eine ruhige Zeile am unteren Rand – keine Karten, keine Kapseln.
struct EditorArea: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        PaneTreeView(node: workspace.layout)
    }
}

struct PaneTreeView: View {
    let node: PaneLayout

    var body: some View {
        if let pane = node.pane {
            PaneView(pane: pane)
        } else if node.orientation == .sideBySide {
            HSplitView {
                ForEach(node.children) { child in
                    PaneTreeView(node: child).frame(minWidth: 160)
                }
            }
        } else {
            VSplitView {
                ForEach(node.children) { child in
                    PaneTreeView(node: child).frame(minHeight: 100)
                }
            }
        }
    }
}

/// Linker Einzug für Tab-Leiste und Statusleiste: beginnt dort, wo der Text beginnt
/// (Breite der Zeilennummern-Spalte plus Textrand). Ohne Zeilennummern bleibt ein kleiner Rand.
private func textColumnInset(showsLineNumbers: Bool, fontSize: Double) -> CGFloat {
    showsLineNumbers ? CGFloat(3) * CGFloat(fontSize * 0.62) + 22 + 8 : 12
}

struct PaneView: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane

    private var isFocused: Bool { workspace.focusedPaneID == pane.id }

    var body: some View {
        Group {
            if let doc = pane.active {
                VStack(spacing: 0) {
                    TabStrip(pane: pane, paneIsFocused: isFocused)
                    Divider()
                    if pane.showsPreview {
                        MarkdownPreviewView(document: doc, revision: doc.revision)
                    } else {
                        EditorTextView(
                            document: doc,
                            pane: pane,
                            wantsFocus: workspace.focusRequest == pane.id,
                            onFocus: { workspace.focusedPaneID = pane.id },
                            onFocusHandled: { workspace.focusRequest = nil }
                        )
                        .id("\(pane.id)-\(doc.id)-\(doc.syntaxExtension)")
                        Divider()
                        StatusBar(pane: pane, document: doc)
                    }
                }
            } else {
                ContentUnavailableView {
                    Label(L("Keine Datei geöffnet"), systemImage: "doc.text")
                } description: {
                    Text(L("Wähle eine Datei in der Seitenleiste oder drücke ⌘P."))
                } actions: {
                    Button(L("Datei öffnen …")) { workspace.openDialog() }
                }
                .contentShape(Rectangle())
                .onTapGesture { workspace.focusedPaneID = pane.id }
            }
        }
        // Ein hierher gezogener Tab wandert in diesen Bereich.
        .dropDestination(for: URL.self) { urls, _ in
            workspace.handleDrop(urls, on: pane)
        }
    }
}

private struct TabWidthsKey: PreferenceKey {
    static var defaultValue: [UUID: CGFloat] = [:]
    static func reduce(value: inout [UUID: CGFloat], nextValue: () -> [UUID: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct TabStrip: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane
    let paneIsFocused: Bool
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("editorFontSize") private var fontSize = 14.0
    @State private var widths: [UUID: CGFloat] = [:]
    @State private var availableWidth: CGFloat = 0

    private var leading: CGFloat {
        max(textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize) - 8, 0)
    }

    private var contentWidth: CGFloat { pane.documents.reduce(0) { $0 + (widths[$1.id] ?? 0) } }

    /// Die Tabs passen nicht mehr in die Zeile.
    private var overflows: Bool { availableWidth > 0 && contentWidth + leading > availableWidth }

    /// Mindestbreite eines Tabs, bevor er ins Überlauf-Menü wandert. Davor werden lange Namen gekürzt (wie in Xcode oder Safari).
    private static let minTabWidth: CGFloat = 110

    /// Welche Tabs in der Zeile Platz haben und wie breit sie höchstens sind: der aktive immer, dazu die übrigen
    /// in Reihenfolge, solange sie mindestens `minTabWidth` bekommen.
    private var layout: (visible: Set<UUID>, cap: CGFloat) {
        guard overflows else { return (Set(pane.documents.map(\.id)), 220) }
        let budget = availableWidth - leading - 56          // Platz für das Überlauf-Menü mit Zähler
        func floorWidth(_ id: UUID) -> CGFloat { min(widths[id] ?? 0, Self.minTabWidth) }
        var ids = Set<UUID>()
        var used: CGFloat = 0
        if let active = pane.activeID {
            ids.insert(active)
            used += floorWidth(active)
        }
        for doc in pane.documents where !ids.contains(doc.id) {
            let width = floorWidth(doc.id)
            if used + width > budget { break }
            ids.insert(doc.id)
            used += width
        }
        // Die sichtbaren Tabs teilen sich den Platz; kürzere behalten ihre natürliche Breite.
        let natural = ids.reduce(CGFloat(0)) { $0 + (widths[$1] ?? 0) }
        let cap = natural <= budget ? 220 : max(Self.minTabWidth, budget / CGFloat(max(1, ids.count)))
        return (ids, cap)
    }

    private func tab(_ doc: Document, cap: CGFloat = 220) -> some View {
        TabItem(pane: pane, doc: doc, isActive: doc.id == pane.activeID, paneIsFocused: paneIsFocused, maxWidth: cap)
    }

    var body: some View {
        // Feste Zeile statt ScrollView: eine ScrollView verschiebt ihren Inhalt unter die Titelleiste.
        // Die Tabs liegen als Overlay auf einer Fläche mit fester Höhe und beliebiger Breite: ihre Gesamtbreite
        // darf nie die Mindestbreite des Bereichs bestimmen, sonst quetscht eine lange Tab-Leiste die Seitenleiste zusammen.
        let (visible, cap) = layout
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .overlay(alignment: .leading) {
                // Sichtbare Tabs; der Tab beginnt an der Trennlinie der Zeilennummern-Spalte.
                HStack(spacing: 0) {
                    ForEach(pane.documents.filter { visible.contains($0.id) }) { doc in tab(doc, cap: cap) }
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.leading, leading)
            }
            // Unsichtbare Messkopie aller Tabs, damit die Breiten auch der ausgeblendeten Tabs bekannt sind.
            .background(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(pane.documents) { doc in
                        tab(doc).background(GeometryReader { proxy in
                            Color.clear.preference(key: TabWidthsKey.self, value: [doc.id: proxy.size.width])
                        })
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onPreferenceChange(TabWidthsKey.self) { widths = $0 }
            }
            .clipped()
            .background(GeometryReader { proxy in
                Color.clear.onAppear { availableWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in availableWidth = width }
            })
            .overlay(alignment: .trailing) {
                if overflows {
                    // Nur die Tabs, die in der Zeile keinen Platz mehr haben.
                    let hidden = pane.documents.filter { !visible.contains($0.id) }
                    Menu {
                        ForEach(hidden) { doc in
                            Button(doc.name) {
                                pane.activeID = doc.id
                                workspace.focusedPaneID = pane.id
                            }
                        }
                    } label: {
                        Label("\(hidden.count)", systemImage: "chevron.down")
                            .labelStyle(.titleAndIcon)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .background(.bar)
                    .accessibilityLabel(L("Weitere Tabs"))
                }
            }
    }
}

private struct TabItem: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane
    let doc: Document
    let isActive: Bool
    let paneIsFocused: Bool
    var maxWidth: CGFloat = 220
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Button {
                pane.activeID = doc.id
                workspace.focusedPaneID = pane.id
            } label: {
                Text(doc.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .fontWeight(isActive ? .semibold : .regular)
                    .foregroundStyle(isActive && paneIsFocused ? .primary : .secondary)
            }
            .buttonStyle(.plain)

            Button { workspace.close(doc, in: pane) } label: {
                Image(systemName: doc.isDirty && !hovering ? "circle.fill" : "xmark")
                    .font(.system(size: doc.isDirty && !hovering ? 7 : 9, weight: .semibold))
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel(L("%@ schließen", doc.name))
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: maxWidth)
        .frame(height: 30)
        .background(isActive ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)) // Zustand, kein Container
        .onHover { hovering = $0 }
        .draggable(Workspace.tabPayload(document: doc, pane: pane))
        // Auf einen Tab gezogen: davor einfügen (innerhalb der Leiste = umsortieren).
        .dropDestination(for: URL.self) { urls, _ in
            guard let position = pane.documents.firstIndex(where: { $0.id == doc.id }) else { return false }
            return workspace.handleDrop(urls, on: pane, at: position)
        }
    }
}

/// Statusleiste unter jedem Editor: Cursor, Sprache, Kodierung, Zeilenende.
private struct StatusBar: View {
    @Environment(Workspace.self) private var workspace
    let pane: Pane
    let document: Document
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("editorFontSize") private var fontSize = 14.0

    static let languages: [(name: String, ext: String)] = [
        ("Klartext", "txt"), ("Swift", "swift"), ("JavaScript", "js"), ("TypeScript", "ts"), ("Python", "py"),
        ("Ruby", "rb"), ("Go", "go"), ("Rust", "rs"), ("Java", "java"), ("C", "c"), ("C++", "cpp"), ("C#", "cs"),
        ("Shell", "sh"), ("JSON", "json"), ("YAML", "yml"), ("TOML", "toml"), ("CSS", "css"), ("Konfiguration (INI/CFG)", "cfg"), ("Markdown", "md"),
    ]

    static let encodings: [(name: String, encoding: String.Encoding)] = [
        ("UTF-8", .utf8), ("UTF-16", .utf16), ("Western (ISO 8859-1)", .isoLatin1),
        ("Western (Mac Roman)", .macOSRoman), ("Western (Windows 1252)", .windowsCP1252),
    ]

    /// BBEdit „Reopen Using Encoding“: bei ungesicherten Änderungen erst nachfragen.
    private func reload(with encoding: String.Encoding) {
        if document.isDirty {
            let alert = NSAlert()
            alert.messageText = L("Ungesicherte Änderungen gehen verloren.")
            alert.informativeText = L("Die Datei wird mit der gewählten Kodierung neu geladen.")
            alert.addButton(withTitle: L("Neu laden"))
            alert.addButton(withTitle: L("Abbrechen"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        do { try document.reload(encoding: encoding) }
        catch { workspace.errorMessage = L("Die Datei lässt sich nicht als %@ lesen.", Document.name(of: encoding)) }
    }

    private var language: String {
        L(SyntaxHighlighter.languageName(forExtension: document.syntaxExtension))
    }

    /// Größe des aktuellen Textes in der gewählten Kodierung (bei sehr großen Dateien geschätzt).
    private var sizeText: String {
        let storage = document.storage
        let bytes: Int
        if storage.length > 2_000_000 {
            bytes = storage.length            // grobe Schätzung ohne den ganzen Text umzuwandeln
        } else {
            _ = document.revision
            bytes = storage.string.data(using: document.encoding, allowLossyConversion: true)?.count ?? storage.length
        }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private var position: String {
        let c = pane.cursor
        var text = Prefs.formatPosition(line: c.line, column: c.column)
        if c.selectionCount > 1 { text += " · " + L("%d Auswahlen", c.selectionCount) }
        if c.selectionLength > 0 { text += " · " + L("%d markiert", c.selectionLength) }
        return text
    }

    var body: some View {
        HStack(spacing: 16) {
            Button(position) {
                workspace.focusedPaneID = pane.id
                workspace.palette = .line
            }
            .buttonStyle(.plain)
            .help(L("Gehe zu Zeile (⌃G)"))
            Spacer()
            Text(sizeText)
                .monospacedDigit()
                .help(L("Dateigröße"))
            Button {
                workspace.focusedPaneID = pane.id
                workspace.palette = .symbols
            } label: {
                Image(systemName: "list.bullet.indent")
            }
            .buttonStyle(.plain)
            .help(L("Gehe zu Symbol (⌘R)"))
            Menu(language) {
                Button(L("Automatisch nach Dateiendung")) { document.languageOverride = nil }
                Divider()
                ForEach(StatusBar.languages, id: \.ext) { entry in
                    Button(L(entry.name)) { document.languageOverride = entry.ext }
                }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(L("Sprache für Syntax-Hervorhebung wählen"))
            Menu(document.encodingName) {
                Section(L("Neu laden mit Kodierung")) {
                    ForEach(StatusBar.encodings, id: \.name) { entry in
                        Button(entry.name) { reload(with: entry.encoding) }
                            .disabled(document.url == nil)
                    }
                }
                Section(L("Speichern mit Kodierung")) {
                    ForEach(StatusBar.encodings, id: \.name) { entry in
                        Button(entry.name) { document.encoding = entry.encoding; document.isDirty = true }
                    }
                }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(L("Kodierung wählen"))
            Menu(document.lineEnding) {
                Button(L("LF (Unix, macOS)")) { document.convertLineEndings(to: "LF") }
                Button(L("CRLF (Windows)")) { document.convertLineEndings(to: "CRLF") }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(L("Zeilenende umwandeln"))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.leading, textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize))
        .padding(.trailing, 12)
        .frame(height: 22)
    }
}
