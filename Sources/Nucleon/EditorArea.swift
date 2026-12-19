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
private func textColumnInset(showsLineNumbers: Bool, fontSize: Double, lines: Int = 0) -> CGFloat {
    let digits = max(3, String(lines).count)           // dieselbe Rechnung wie in LineNumberRuler
    return showsLineNumbers ? CGFloat(digits) * CGFloat(fontSize * 0.62) + 22 + 8 : 12
}

struct PaneView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.openWindow) private var openWindow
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
                    if !TipJar.shared.products.isEmpty {
                        Button(L("Nucleon unterstützen"), systemImage: "heart") { openWindow(id: "support") }
                            .buttonStyle(.link)
                    }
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
        max(textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize, lines: pane.active?.lineCount ?? 0) - 8, 0)
    }

    private var contentWidth: CGFloat { pane.documents.reduce(0) { $0 + (widths[$1.id] ?? 0) } }

    /// Die Tabs passen nicht mehr in die Zeile.
    private var overflows: Bool { availableWidth > 0 && contentWidth + leading > availableWidth }

    /// Mindestbreite eines Tabs, bevor er aus der Zeile rutscht. Davor werden lange Namen gekürzt (wie in Xcode oder Safari).
    private static let minTabWidth: CGFloat = 110
    /// Platz rechts für Pfeile und Überlauf-Menü (wird nach dem ersten Zeichnen gemessen).
    @State private var controlsWidth: CGFloat = 100

    /// Erster sichtbarer Tab. Die Leiste lässt sich verschieben (Pfeile, Trackpad, Mausrad).
    @State private var start = 0
    @State private var scrollAccumulator: CGFloat = 0

    /// So viel vom vorherigen Tab schaut links neben der Trennlinie herein, wenn die Leiste verschoben ist.
    private static let peek: CGFloat = 44
    private func budgetWidth(from: Int) -> CGFloat {
        availableWidth - leading - (overflows ? controlsWidth : 0) - (overflows && from > 0 ? Self.peek : 0)
    }

    /// Welche Tabs ab `from` in die Zeile passen (mindestens einer) und wie breit sie höchstens sind.
    private func window(from: Int) -> (indices: [Int], cap: CGFloat) {
        let docs = pane.documents
        guard !docs.isEmpty else { return ([], 220) }
        guard overflows else { return (Array(docs.indices), 220) }
        let first = min(max(0, from), docs.count - 1)
        let budget = budgetWidth(from: first)
        var indices: [Int] = []
        var used: CGFloat = 0
        for index in first..<docs.count {
            let width = min(widths[docs[index].id] ?? 0, Self.minTabWidth)
            if !indices.isEmpty, used + width > budget { break }
            indices.append(index)
            used += width
        }
        // Die sichtbaren Tabs teilen sich den Platz; kürzere behalten ihre natürliche Breite.
        let natural = indices.reduce(CGFloat(0)) { $0 + (widths[docs[$1].id] ?? 0) }
        let cap = natural <= budget ? 220 : max(Self.minTabWidth, budget / CGFloat(max(1, indices.count)))
        return (indices, cap)
    }

    /// Der Ausschnitt beginnt nie so weit rechts, dass hinter dem letzten Tab Platz bleibt, während vorne Tabs fehlen
    /// (z. B. nach dem Schließen von Tabs): die übrigen füllen dann die Breite.
    private var shownStart: Int {
        let count = pane.documents.count
        var from = min(max(0, start), max(0, count - 1))
        while from > 0, window(from: from - 1).indices.last == count - 1 { from -= 1 }
        return from
    }

    /// Verschiebt den Ausschnitt so, dass der aktive Tab zu sehen ist.
    private func revealActive() {
        start = shownStart
        guard let active = pane.activeID, let index = pane.documents.firstIndex(where: { $0.id == active }) else { return }
        if !overflows { start = 0; return }
        if index < start { start = index; return }
        while start < index, !(window(from: start).indices.contains(index)) { start += 1 }
    }

    private func shift(_ delta: Int) {
        start = min(max(0, shownStart + delta), max(0, pane.documents.count - 1))
    }

    private func tab(_ doc: Document, cap: CGFloat = 220) -> some View {
        TabItem(pane: pane, doc: doc, isActive: doc.id == pane.activeID, paneIsFocused: paneIsFocused, maxWidth: cap)
    }

    var body: some View {
        // Feste Zeile statt ScrollView: eine ScrollView verschiebt ihren Inhalt unter die Titelleiste.
        // Die Tabs liegen als Overlay auf einer Fläche mit fester Höhe und beliebiger Breite: ihre Gesamtbreite
        // darf nie die Mindestbreite des Bereichs bestimmen, sonst quetscht eine lange Tab-Leiste die Seitenleiste zusammen.
        let (indices, cap) = window(from: shownStart)
        let docs = pane.documents
        let canLeft = overflows && (indices.first ?? 0) > 0
        let canRight = overflows && (indices.last ?? 0) < docs.count - 1
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .overlay(alignment: .leading) {
                // Die Tabs beginnen an der Trennlinie der Zeilennummern-Spalte. Der nächste Tab schaut rechts zur Hälfte
                // herein und wird an den Pfeilen abgeschnitten; links schaut der vorherige rechts neben der Trennlinie herein.
                let shown = overflows && canRight ? indices + [(indices.last ?? 0) + 1] : indices
                let previous: Document? = canLeft && (indices.first ?? 0) > 0 ? docs[(indices.first ?? 0) - 1] : nil
                let previousWidth = previous.map { min(widths[$0.id] ?? 0, cap) } ?? 0
                HStack(spacing: 0) {
                    if let previous { tab(previous, cap: cap) }
                    ForEach(shown.filter { docs.indices.contains($0) }.map { docs[$0] }) { doc in tab(doc, cap: cap) }
                }
                .fixedSize(horizontal: true, vertical: false)
                .offset(x: previous == nil ? 0 : Self.peek - previousWidth)
                .frame(width: overflows ? max(0, availableWidth - controlsWidth - leading) : nil, alignment: .leading)
                .clipped()
                // Weicher Rand statt harter Kante, wo der angeschnittene Tab unter den Pfeilen endet.
                .mask {
                    HStack(spacing: 0) {
                        if overflows && canLeft {
                            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 40)
                        }
                        Rectangle()
                        if overflows && canRight {
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 40)
                        }
                    }
                }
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
            // Trackpad (zwei Finger seitwärts) und Mausrad verschieben die Leiste.
            .background(ScrollWheelCatcher { delta in
                guard overflows else { return false }
                scrollAccumulator += delta
                if abs(scrollAccumulator) >= 24 {
                    shift(scrollAccumulator < 0 ? 1 : -1)
                    scrollAccumulator = 0
                }
                return true
            })
            .overlay(alignment: .trailing) {
                if overflows {
                    HStack(spacing: 2) {
                        Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                            .disabled(!canLeft)
                            .accessibilityLabel(L("Tabs nach links"))
                        Button { shift(1) } label: { Image(systemName: "chevron.right") }
                            .disabled(!canRight)
                            .accessibilityLabel(L("Tabs nach rechts"))
                        // Alle Tabs, die gerade nicht in der Zeile stehen.
                        let hidden = docs.indices.filter { !indices.contains($0) }.map { docs[$0] }
                        Menu {
                            ForEach(hidden) { doc in
                                Button(doc.name) {
                                    pane.activeID = doc.id
                                    workspace.focusedPaneID = pane.id
                                }
                            }
                        } label: {
                            Label("\(hidden.count)", systemImage: "list.bullet")
                                .labelStyle(.titleAndIcon)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .disabled(hidden.isEmpty)
                        .accessibilityLabel(L("Weitere Tabs"))
                    }
                    .buttonStyle(.borderless)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .background(GeometryReader { proxy in
                        Color.clear
                            .onAppear { controlsWidth = proxy.size.width }
                            .onChange(of: proxy.size.width) { _, width in controlsWidth = width }
                    })
                }
            }
            .onChange(of: pane.activeID) { _, _ in revealActive() }
            .onChange(of: availableWidth) { _, _ in revealActive() }
            .onChange(of: widths) { _, _ in revealActive() }
            .onChange(of: pane.documents.count) { _, _ in
                start = min(start, max(0, pane.documents.count - 1))
                revealActive()
            }
    }
}

/// Fängt waagerechtes (und senkrechtes) Scrollen über der Tab-Leiste ab, ohne Klicks zu stören.
private struct ScrollWheelCatcher: NSViewRepresentable {
    let onScroll: (CGFloat) -> Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.view = view
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard let view = context.coordinator.view, let window = view.window, event.window === window else { return event }
            let point = view.convert(event.locationInWindow, from: nil)
            guard view.bounds.contains(point) else { return event }
            let dx = event.scrollingDeltaX, dy = event.scrollingDeltaY
            let delta = abs(dx) >= abs(dy) ? dx : dy
            return context.coordinator.onScroll(delta) ? nil : event
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) { context.coordinator.onScroll = onScroll }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onScroll) }

    final class Coordinator {
        weak var view: NSView?
        var monitor: Any?
        var onScroll: (CGFloat) -> Bool
        init(_ onScroll: @escaping (CGFloat) -> Bool) { self.onScroll = onScroll }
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
        .padding(.leading, textColumnInset(showsLineNumbers: showLineNumbers, fontSize: fontSize, lines: document.lineCount))
        .padding(.trailing, 12)
        .frame(height: 22)
    }
}
