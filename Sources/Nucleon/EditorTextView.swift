import SwiftUI
import AppKit

/// NSTextView mit semantischen Systemfarben und Monospace-Systemschrift.
struct EditorTextView: NSViewRepresentable {
    let document: Document
    @AppStorage("editorFontSize") private var fontSize = 13.0
    @AppStorage("editorWrapLines") private var wrapLines = true

    func makeCoordinator() -> Coordinator { Coordinator(document) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        let tv = scroll.documentView as! NSTextView
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.textContainerInset = NSSize(width: 12, height: 10)
        tv.textColor = .textColor
        tv.drawsBackground = false
        tv.string = document.text
        tv.setAccessibilityLabel(document.name)
        context.coordinator.textView = tv
        context.coordinator.highlight()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? NSTextView else { return }
        tv.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)

        if wrapLines {
            tv.isHorizontallyResizable = false
            tv.textContainer?.widthTracksTextView = true
            scroll.hasHorizontalScroller = false
        } else {
            tv.isHorizontallyResizable = true
            tv.textContainer?.widthTracksTextView = false
            tv.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            scroll.hasHorizontalScroller = true
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let document: Document
        weak var textView: NSTextView?
        private let rules: [SyntaxRule]
        private var pending: DispatchWorkItem?

        init(_ document: Document) {
            self.document = document
            if let syntax = SyntaxHighlighter.syntax(forExtension: document.url?.pathExtension ?? "") {
                rules = SyntaxHighlighter.rules(for: syntax)
            } else {
                rules = []
            }
        }

        func highlight() {
            guard let tv = textView else { return }
            SyntaxHighlighter.apply(rules, to: tv)
        }

        private func scheduleHighlight() {
            pending?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.highlight() }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            document.text = tv.string
            document.isDirty = true
            scheduleHighlight()
        }
    }
}
