import AppKit

/// Bearbeitungsbefehle für das Menü. Sie wirken auf den aktuellen Texteditor (First Responder)
/// und laufen über `shouldChangeText`/`didChangeText`, damit Undo, „geändert“-Status und Highlighting funktionieren.
enum EditorActions {
    static var textView: NSTextView? {
        guard let tv = NSApp.keyWindow?.firstResponder as? NSTextView, !tv.isFieldEditor, tv.isEditable else { return nil }
        return tv
    }

    /// Schickt eine Standardaktion die Responder-Kette entlang (wie ein Tastaturkürzel).
    static func send(_ selector: Selector) {
        NSApp.sendAction(selector, to: nil, from: nil)
    }

    /// Such-Aktionen des Textsystems (Suchleiste, Nächster/Vorheriger Treffer …).
    static func find(_ action: NSTextFinder.Action) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        NSApp.sendAction(#selector(NSResponder.performTextFinderAction(_:)), to: nil, from: item)
    }

    private static func replace(_ tv: NSTextView, range: NSRange, with string: String, select: NSRange? = nil) {
        guard tv.shouldChangeText(in: range, replacementString: string) else { return }
        tv.textStorage?.replaceCharacters(in: range, with: string)
        tv.didChangeText()
        if let select { tv.setSelectedRange(select) }
    }

    private static func length(_ s: String) -> Int { (s as NSString).length }

    // MARK: Zeilen

    static func moveLines(up: Bool) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        let block = ns.lineRange(for: tv.selectedRange())

        if up {
            guard block.location > 0 else { return }
            let prev = ns.lineRange(for: NSRange(location: block.location - 1, length: 0))
            var blockText = ns.substring(with: block)
            var prevText = ns.substring(with: prev)
            if !blockText.hasSuffix("\n") { blockText += "\n"; prevText.removeLast() }
            replace(tv, range: NSUnionRange(prev, block), with: blockText + prevText,
                    select: NSRange(location: prev.location, length: block.length))
        } else {
            guard NSMaxRange(block) < ns.length else { return }
            let next = ns.lineRange(for: NSRange(location: NSMaxRange(block), length: 0))
            var nextText = ns.substring(with: next)
            var blockText = ns.substring(with: block)
            if !nextText.hasSuffix("\n") { nextText += "\n"; blockText.removeLast() }
            replace(tv, range: NSUnionRange(block, next), with: nextText + blockText,
                    select: NSRange(location: block.location + length(nextText), length: length(blockText)))
        }
    }

    static func duplicateLines() {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        let block = ns.lineRange(for: tv.selectedRange())
        let text = ns.substring(with: block)
        let insertion = text.hasSuffix("\n") ? text : "\n" + text
        let start = NSMaxRange(block)
        replace(tv, range: NSRange(location: start, length: 0), with: insertion,
                select: NSRange(location: start + length(insertion) - length(text), length: length(text)))
    }

    static func deleteLines() {
        guard let tv = textView else { return }
        let block = (tv.string as NSString).lineRange(for: tv.selectedRange())
        replace(tv, range: block, with: "", select: NSRange(location: block.location, length: 0))
    }

    static func joinLines() {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        var block = ns.lineRange(for: tv.selectedRange())
        // Eine einzelne Zeile wird mit der folgenden verbunden.
        if ns.substring(with: block).filter({ $0 == "\n" }).count <= 1, NSMaxRange(block) < ns.length {
            block = NSUnionRange(block, ns.lineRange(for: NSRange(location: NSMaxRange(block), length: 0)))
        }
        let text = ns.substring(with: block)
        let trailing = text.hasSuffix("\n")
        let body = trailing ? String(text.dropLast()) : text
        let joined = body.replacingOccurrences(of: #"[ \t]*\r?\n[ \t]*"#, with: " ", options: .regularExpression)
        let result = joined + (trailing ? "\n" : "")
        replace(tv, range: block, with: result, select: NSRange(location: block.location, length: length(joined)))
    }

    static func toggleComment(prefix: String) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        let block = ns.lineRange(for: tv.selectedRange())
        let original = ns.substring(with: block)
        let lines = original.components(separatedBy: "\n")

        let content = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let allCommented = !content.isEmpty && content.allSatisfy {
            $0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix)
        }

        let changed = lines.map { line -> String in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return line }
            let indentCount = line.prefix { $0 == " " || $0 == "\t" }.count
            let indent = String(line.prefix(indentCount))
            var rest = String(line.dropFirst(indentCount))
            if allCommented {
                rest = String(rest.dropFirst(prefix.count))
                if rest.hasPrefix(" ") { rest = String(rest.dropFirst()) }
                return indent + rest
            }
            return indent + prefix + " " + rest
        }
        let result = changed.joined(separator: "\n")
        replace(tv, range: block, with: result,
                select: NSRange(location: block.location, length: length(result) - (result.hasSuffix("\n") ? 1 : 0)))
    }

    // MARK: Text

    static func transformSelection(_ transform: (String) -> String) {
        guard let tv = textView else { return }
        if tv.selectedRange().length == 0 { tv.selectWord(nil) }
        let range = tv.selectedRange()
        guard range.length > 0 else { return }
        let result = transform((tv.string as NSString).substring(with: range))
        replace(tv, range: range, with: result, select: NSRange(location: range.location, length: length(result)))
    }

    // MARK: Navigation

    static func goToLine(_ number: Int) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        var line = 1, index = 0
        while line < number && index < ns.length {
            index = NSMaxRange(ns.lineRange(for: NSRange(location: index, length: 0)))
            line += 1
        }
        tv.setSelectedRange(NSRange(location: min(index, ns.length), length: 0))
        tv.scrollRangeToVisible(tv.selectedRange())
        tv.window?.makeFirstResponder(tv)
    }

    static func copyPath(_ url: URL?) {
        guard let url else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }
}
