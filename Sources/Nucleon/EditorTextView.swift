import SwiftUI
import AppKit

/// Textansicht, die ihren Bereich als fokussiert meldet, sobald sie die Tastatur übernimmt.
final class FocusingTextView: NSTextView {
    var onFocus: (() -> Void)?
    var paneID: UUID?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { onFocus?() }
        return accepted
    }
}

/// NSTextView mit gemeinsamem Textspeicher, Zeilennummern, Git-Markierungen und Klammerabgleich.
/// Semantische Systemfarben und Monospace-Systemschrift.
struct EditorTextView: NSViewRepresentable {
    let document: Document
    let pane: Pane
    let wantsFocus: Bool
    let onFocus: () -> Void
    let onFocusHandled: () -> Void

    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("showGitMarks") private var showGitMarks = true
    @AppStorage("matchBrackets") private var matchBrackets = true
    @AppStorage("spellCheck") private var spellCheck = false

    func makeCoordinator() -> Coordinator { Coordinator(document, pane: pane) }

    func makeNSView(context: Context) -> NSScrollView {
        // Eigener Layout-Manager pro Ansicht, der Textspeicher gehört dem Dokument.
        let layout = NSLayoutManager()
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
        tv.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)
        tv.delegate = context.coordinator
        tv.setAccessibilityLabel(document.name)
        tv.paneID = pane.id
        tv.onFocus = onFocus

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.documentView = tv

        let ruler = LineNumberRuler(scrollView: scroll, textView: tv, document: document)
        scroll.verticalRulerView = ruler
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = showLineNumbers

        context.coordinator.attach(textView: tv, layoutManager: layout)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? FocusingTextView,
              let container = tv.textContainer else { return }
        tv.onFocus = onFocus
        tv.paneID = pane.id
        context.coordinator.matchBrackets = matchBrackets
        if tv.isContinuousSpellCheckingEnabled != spellCheck { tv.isContinuousSpellCheckingEnabled = spellCheck }

        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        if tv.font != font { tv.font = font }

        if wrapLines {
            tv.isHorizontallyResizable = false
            container.widthTracksTextView = true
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

    final class Coordinator: NSObject, NSTextViewDelegate {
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

        func attach(textView: NSTextView, layoutManager: NSLayoutManager) {
            self.textView = textView
            self.layoutManager = layoutManager
            highlight()
            // Änderungen am gemeinsamen Textspeicher (auch aus einer anderen Ansicht) markieren und neu einfärben.
            observer = NotificationCenter.default.addObserver(
                forName: NSTextStorage.didProcessEditingNotification,
                object: document.storage,
                queue: nil
            ) { [weak self] _ in
                guard let self, self.document.storage.editedMask.contains(.editedCharacters) else { return }
                self.document.isDirty = true
                self.document.revision += 1
                self.scheduleHighlight()
            }
        }

        func detach() {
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

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            pane.cursor = document.cursorInfo(in: tv)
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
