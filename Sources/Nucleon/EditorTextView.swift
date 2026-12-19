import SwiftUI
import AppKit

/// NSTextView mit gemeinsamem Textspeicher, Zeilennummern, Git-Markierungen und Klammerabgleich.
/// Semantische Systemfarben und Monospace-Systemschrift; Verhalten und Maße nach Atoms Einstellungen.
struct EditorTextView: NSViewRepresentable {
    let document: Document
    let pane: Pane
    let wantsFocus: Bool
    let onFocus: () -> Void
    let onFocusHandled: () -> Void

    @AppStorage("editorFontSize") private var fontSize = 14.0
    @AppStorage("editorFontFamily") private var fontFamily = ""
    @AppStorage("editorLineHeight") private var lineHeight = 1.5
    @AppStorage("editorTabLength") private var tabLength = 2
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("editorWrapAtPreferred") private var wrapAtPreferred = false
    @AppStorage("editorPreferredLineLength") private var preferredLineLength = 80
    @AppStorage("editorShowInvisibles") private var showInvisibles = false
    @AppStorage("wrapGuideColumn") private var wrapGuideColumn = 80
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("showGitMarks") private var showGitMarks = true
    @AppStorage("matchBrackets") private var matchBrackets = true
    @AppStorage("spellCheck") private var spellCheck = false
    @AppStorage("colorTheme") private var colorTheme = "system"

    func makeCoordinator() -> Coordinator { Coordinator(document, pane: pane) }

    func makeNSView(context: Context) -> NSScrollView {
        // Eigener Layout-Manager pro Ansicht, der Textspeicher gehört dem Dokument.
        let layout = FoldingLayoutManager()
        // Große Dateien: nur den sichtbaren Teil setzen statt den ganzen Text vorab (sonst dauert das Öffnen Sekunden).
        layout.allowsNonContiguousLayout = document.storage.length > 300_000
        document.storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)

        let tv = FocusingTextView(frame: .zero, textContainer: container)
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.isRichText = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.textContainerInset = NSSize(width: 8, height: 10)
        tv.drawsBackground = false
        tv.textColor = .textColor
        tv.font = Prefs.font(size: fontSize)
        tv.delegate = context.coordinator
        tv.setAccessibilityLabel(document.name)
        tv.paneID = pane.id
        tv.onFocus = onFocus
        tv.snippetExtension = document.syntaxExtension

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.documentView = tv

        let ruler = LineNumberRuler(scrollView: scroll, textView: tv, document: document)
        scroll.verticalRulerView = ruler
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = showLineNumbers

        context.coordinator.attach(textView: tv, layoutManager: layout, scroll: scroll)
        context.coordinator.restoreViewState()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? FocusingTextView,
              let container = tv.textContainer else { return }
        tv.onFocus = onFocus
        tv.paneID = pane.id
        tv.snippetExtension = document.syntaxExtension
        tv.wrapGuideColumn = max(0, wrapGuideColumn)
        context.coordinator.matchBrackets = matchBrackets
        if tv.isContinuousSpellCheckingEnabled != spellCheck { tv.isContinuousSpellCheckingEnabled = spellCheck }
        // Unsichtbare Zeichen zeichnet die Ansicht selbst (der Systemweg malt sie in dunklem Grau, auf dunklem Grund kaum zu sehen).
        tv.showsInvisibles = showInvisibles

        // Schrift, Zeilenhöhe, Tabbreite und Farbschema nur neu setzen, wenn sich etwas geändert hat.
        let theme = Theme.current
        let font = Prefs.font(size: fontSize)
        let preferred = preferredLineLength
        let styleKey = "\(colorTheme)|\(fontFamily)|\(font.fontName)|\(fontSize)|\(lineHeight)|\(tabLength)|\(theme.id)"
        if context.coordinator.styleKey != styleKey {
            context.coordinator.styleKey = styleKey
            tv.font = font
            let advance = ("M" as NSString).size(withAttributes: [.font: font]).width
            let style = NSMutableParagraphStyle()
            style.lineSpacing = max(0, CGFloat(lineHeight) - 1) * (font.ascender - font.descender + font.leading)
            style.tabStops = []
            style.defaultTabInterval = advance * CGFloat(max(1, tabLength))
            tv.defaultParagraphStyle = style
            var typing = tv.typingAttributes
            typing[.paragraphStyle] = style
            typing[.font] = font
            tv.typingAttributes = typing
            if let storage = tv.textStorage, storage.length > 0 {
                storage.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: storage.length))
            }
            tv.textColor = theme.foreground ?? .textColor
            tv.insertionPointColor = theme.foreground ?? .controlTextColor
            tv.drawsBackground = theme.background != nil
            if let bg = theme.background { tv.backgroundColor = bg }
            scroll.drawsBackground = theme.background != nil
            if let bg = theme.background { scroll.backgroundColor = bg }
            context.coordinator.highlight()
        }

        if wrapLines {
            tv.isHorizontallyResizable = false
            if wrapAtPreferred {
                // Umbruch bei der „bevorzugten Zeilenlänge“ statt an der Fensterbreite.
                let advance = ("M" as NSString).size(withAttributes: [.font: font]).width
                container.widthTracksTextView = false
                container.containerSize = NSSize(width: advance * CGFloat(max(1, preferred)) + container.lineFragmentPadding * 2,
                                                 height: CGFloat.greatestFiniteMagnitude)
            } else {
                container.widthTracksTextView = true
            }
            scroll.hasHorizontalScroller = false
        } else {
            tv.isHorizontallyResizable = true
            container.widthTracksTextView = false
            container.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            scroll.hasHorizontalScroller = true
        }

        scroll.rulersVisible = showLineNumbers
        if let ruler = scroll.verticalRulerView as? LineNumberRuler {
            ruler.showsMarks = showGitMarks
            ruler.fontSize = CGFloat(fontSize)
            ruler.needsDisplay = true
        }

        if wantsFocus {
            DispatchQueue.main.async {
                tv.window?.makeFirstResponder(tv)
                onFocusHandled()
            }
        }
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        coordinator.detach()
    }

    // MARK: Coordinator

    final class Coordinator: NSObject, NSTextViewDelegate, NSLayoutManagerDelegate {
        let document: Document
        let pane: Pane
        var matchBrackets = true
        private weak var textView: NSTextView?
        private var layoutManager: NSLayoutManager?
        private var observer: NSObjectProtocol?
        private let rules: [SyntaxRule]
        private let treeSitter: TreeSitterHighlighter?
        private var pending: DispatchWorkItem?
        private var bracketRanges: [NSRange] = []
        var styleKey = ""

        init(_ document: Document, pane: Pane) {
            self.document = document
            self.pane = pane
            treeSitter = TreeSitterHighlighter(forExtension: document.syntaxExtension)
            if let syntax = SyntaxHighlighter.syntax(forExtension: document.syntaxExtension) {
                rules = SyntaxHighlighter.rules(for: syntax)
            } else {
                rules = []
            }
        }

        private weak var scrollView: NSScrollView?
        private var restoring = true          // bis das erste Layout steht, nichts aufzeichnen
        private var boundsObserver: NSObjectProtocol?

        func attach(textView: NSTextView, layoutManager: NSLayoutManager, scroll: NSScrollView) {
            self.textView = textView
            self.layoutManager = layoutManager
            self.scrollView = scroll
            layoutManager.delegate = self
            scroll.contentView.postsBoundsChangedNotifications = true
            boundsObserver = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main
            ) { [weak self] _ in self?.saveViewState() }
            highlight()
            // Änderungen am gemeinsamen Textspeicher (auch aus einer anderen Ansicht) markieren und neu einfärben.
            observer = NotificationCenter.default.addObserver(
                forName: NSTextStorage.didProcessEditingNotification,
                object: document.storage,
                queue: nil
            ) { [weak self] _ in
                guard let self, self.document.storage.editedMask.contains(.editedCharacters) else { return }
                self.document.isDirty = true
                Recovery.schedule(self.document)
                self.document.revision += 1
                (self.textView as? FocusingTextView)?.adjustFolds(editedRange: self.document.storage.editedRange,
                                                                    delta: self.document.storage.changeInLength)
                self.scheduleHighlight()
            }
        }

        /// Merkt sich Scrollposition und Auswahl dieser Ansicht (nicht, solange die alte Position noch einspielt).
        func saveViewState() {
            guard !restoring, let tv = textView, let scroll = scrollView else { return }
            document.viewStates[pane.id] = Document.ViewState(scrollY: max(0, scroll.contentView.bounds.origin.y + scroll.contentInsets.top),
                                                             selection: tv.selectedRange())
        }

        /// Stellt Scrollposition und Auswahl wieder her. Das Layout steht erst nach dem ersten Durchlauf,
        /// deshalb zweimal (sofort danach und kurz darauf).
        func restoreViewState() {
            let saved = document.viewStates[pane.id]
            func apply() {
                guard let saved, let tv = self.textView, let scroll = self.scrollView, let container = tv.textContainer else { return }
                let length = (tv.string as NSString).length
                let loc = min(saved.selection.location, length)
                tv.setSelectedRange(NSRange(location: loc, length: min(saved.selection.length, length - loc)))
                if length > 300_000 {
                    tv.layoutManager?.ensureLayout(forBoundingRect: NSRect(x: 0, y: max(0, saved.scrollY - 200), width: container.size.width, height: scroll.contentView.bounds.height + 400), in: container)
                } else {
                    tv.layoutManager?.ensureLayout(for: container)
                }
                let inset = scroll.contentInsets
                let maxOffset = max(0, tv.frame.height + inset.top + inset.bottom - scroll.contentView.bounds.height)
                // Nur die Höhe setzen. Die waagerechte Lage bestimmt AppKit selbst (die Zeilennummern-Spalte
                // liegt über dem Inhalt, der Ursprung steht deshalb nicht bei 0). Ein festes x verschob den Text unter die Spalte.
                let keepX = scroll.contentView.bounds.origin.x
                scroll.contentView.scroll(to: NSPoint(x: keepX, y: max(0, min(saved.scrollY, maxOffset)) - inset.top))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            DispatchQueue.main.async { apply() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                apply()
                self?.restoring = false
            }
        }

        /// Bei großen Dateien entsteht das Layout nach und nach im Hintergrund: Zeilennummern danach neu zeichnen.
        func layoutManager(_ layoutManager: NSLayoutManager, didCompleteLayoutFor textContainer: NSTextContainer?, atEnd layoutFinishedFlag: Bool) {
            scrollView?.verticalRulerView?.needsDisplay = true
        }

        func detach() {
            saveViewState()
            if let boundsObserver { NotificationCenter.default.removeObserver(boundsObserver) }
            boundsObserver = nil
            pending?.cancel()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            if let layoutManager { document.storage.removeLayoutManager(layoutManager) }
            layoutManager = nil
        }

        func highlight() {
            guard let tv = textView else { return }
            // Tree-sitter, wenn es für die Sprache eine Grammatik gibt – sonst die Regex-Färbung.
            if let treeSitter, treeSitter.apply(to: tv) { return }
            SyntaxHighlighter.apply(rules, to: tv)
        }

        private func scheduleHighlight() {
            pending?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.highlight() }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }

        /// Vorschläge: Wörter aus dem Dokument, häufige zuerst. Von Hand (⌥⎋) kommen sonst auch Wörterbuchwörter dazu.
        func textView(_ textView: NSTextView, completions words: [String], forPartialWordRange charRange: NSRange,
                      indexOfSelectedItem index: UnsafeMutablePointer<Int>?) -> [String] {
            let ns = textView.string as NSString
            guard charRange.location != NSNotFound, NSMaxRange(charRange) <= ns.length else { return words }
            let prefix = ns.substring(with: charRange)
            var found: [String: Int] = [:]
            if ns.length < 600_000, let regex = try? NSRegularExpression(pattern: "[\\p{L}_][\\p{L}\\p{N}_]*") {
                regex.enumerateMatches(in: textView.string, range: NSRange(location: 0, length: ns.length)) { match, _, _ in
                    guard let range = match?.range, range.length > prefix.count, range.location != charRange.location else { return }
                    let word = ns.substring(with: range)
                    if word.range(of: prefix, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil { found[word, default: 0] += 1 }
                }
            }
            let ranked = found.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
                .prefix(30).map(\.key)
            if (textView as? FocusingTextView)?.suggestingAutomatically == true { return Array(ranked) }
            return ranked.isEmpty ? words : Array(ranked) + words.filter { !ranked.contains($0) }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            pane.cursor = document.cursorInfo(in: tv)
            saveViewState()
            updateBracketMatch(in: tv)
        }

        // MARK: Klammerabgleich

        private func updateBracketMatch(in tv: NSTextView) {
            guard let layout = tv.layoutManager else { return }
            let length = (tv.string as NSString).length
            for range in bracketRanges where NSMaxRange(range) <= length {
                layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: range)
            }
            bracketRanges = []

            let selections = tv.selectedRanges.map(\.rangeValue)
            guard matchBrackets, selections.count == 1, selections[0].length == 0 else { return }
            let ns = tv.string as NSString
            let caret = selections[0].location
            let pairs: [unichar: unichar] = [40: 41, 91: 93, 123: 125]          // ( [ {  →  ) ] }
            let reverse: [unichar: unichar] = [41: 40, 93: 91, 125: 123]
            let limit = 20_000

            for index in [caret - 1, caret] where index >= 0 && index < ns.length {
                let ch = ns.character(at: index)
                var match: Int?
                if let close = pairs[ch] {
                    var depth = 0
                    var i = index + 1
                    while i < ns.length && i - index < limit {
                        let c = ns.character(at: i)
                        if c == ch { depth += 1 }
                        else if c == close { if depth == 0 { match = i; break }; depth -= 1 }
                        i += 1
                    }
                } else if let open = reverse[ch] {
                    var depth = 0
                    var i = index - 1
                    while i >= 0 && index - i < limit {
                        let c = ns.character(at: i)
                        if c == ch { depth += 1 }
                        else if c == open { if depth == 0 { match = i; break }; depth -= 1 }
                        i -= 1
                    }
                }
                if let match {
                    bracketRanges = [NSRange(location: index, length: 1), NSRange(location: match, length: 1)]
                    for range in bracketRanges {
                        layout.addTemporaryAttribute(.backgroundColor,
                                                     value: NSColor.systemYellow.withAlphaComponent(0.35),
                                                     forCharacterRange: range)
                    }
                    return
                }
            }
        }
    }
}
