import AppKit

/// Bearbeitungsbefehle für das Menü. Sie wirken auf den aktuellen Texteditor (First Responder)
/// und laufen über `shouldChangeText`/`didChangeText`, damit Undo, „geändert“-Status und Highlighting funktionieren.
enum EditorActions {
    /// Der Editor mit Tastaturfokus – oder, wenn der Fokus woanders liegt (Seitenleiste), der Editor des fokussierten Bereichs.
    static var textView: NSTextView? {
        guard let window = NSApp.keyWindow else { return nil }
        if let tv = window.firstResponder as? NSTextView, !tv.isFieldEditor, tv.isEditable { return tv }
        let candidates = editors(in: window.contentView)
        let focused = Workspace.frontmost?.focusedPaneID
        return candidates.first { $0.paneID == focused } ?? candidates.first
    }

    private static func editors(in view: NSView?) -> [FocusingTextView] {
        guard let view else { return [] }
        if let tv = view as? FocusingTextView { return [tv] }
        return view.subviews.flatMap { editors(in: $0) }
    }

    /// Faltungsbefehle wirken auf den aktuellen Editor.
    static func folding(_ action: (FocusingTextView) -> Void) {
        if let tv = textView as? FocusingTextView { action(tv) }
    }

    /// Fügt ein Snippet an der Cursorposition (oder anstelle der Auswahl) ein.
    static func insertSnippet(_ snippet: Snippet) {
        guard let tv = textView as? FocusingTextView else { return }
        tv.window?.makeFirstResponder(tv)
        tv.expand(snippet, replacing: tv.selectedRange())
    }

    /// Wendet eine Textfunktion auf die Auswahl an (ganze Zeilen); ohne Auswahl auf das ganze Dokument.
    static func transformText(_ transform: (String) -> String) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        var range = tv.selectedRange()
        range = range.length == 0 ? NSRange(location: 0, length: ns.length) : ns.lineRange(for: range)
        guard range.length > 0 else { return }
        let result = transform(ns.substring(with: range))
        replace(tv, range: range, with: result, select: NSRange(location: range.location, length: length(result)))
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

    // MARK: Mehrfachauswahl (NSTextView bearbeitet mehrere Auswahlbereiche gleichzeitig)

    private static func setRanges(_ tv: NSTextView, _ ranges: [NSRange]) {
        guard !ranges.isEmpty else { return }
        if let focusing = tv as? FocusingTextView {
            focusing.setMultiSelection(ranges)
            return
        }
        tv.setSelectedRanges(ranges.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
        if let last = ranges.last { tv.scrollRangeToVisible(last) }
    }

    private static func currentRanges(_ tv: NSTextView) -> [NSRange] {
        (tv as? FocusingTextView)?.allRanges ?? tv.selectedRanges.map(\.rangeValue)
    }

    /// ⌘D: nächstes Vorkommen des markierten Textes zur Auswahl hinzufügen.
    static func selectNextOccurrence() {
        guard let tv = textView else { return }
        var ranges = currentRanges(tv)
        guard let last = ranges.last else { return }
        if last.length == 0 { tv.selectWord(nil); return }
        let ns = tv.string as NSString
        let needle = ns.substring(with: last)
        var found = ns.range(of: needle, options: [], range: NSRange(location: NSMaxRange(last), length: ns.length - NSMaxRange(last)))
        if found.location == NSNotFound {
            found = ns.range(of: needle, options: [], range: NSRange(location: 0, length: ns.length))
        }
        guard found.location != NSNotFound, !ranges.contains(found) else { return }
        ranges.append(found)
        setRanges(tv, ranges)
    }

    /// Alle Vorkommen des markierten Textes auswählen.
    static func selectAllOccurrences() {
        guard let tv = textView else { return }
        if tv.selectedRange().length == 0 { tv.selectWord(nil) }
        let current = tv.selectedRange()
        guard current.length > 0 else { return }
        let ns = tv.string as NSString
        let needle = ns.substring(with: current)
        var ranges: [NSRange] = []
        var location = 0
        while location < ns.length {
            let r = ns.range(of: needle, options: [], range: NSRange(location: location, length: ns.length - location))
            if r.location == NSNotFound { break }
            ranges.append(r)
            location = NSMaxRange(r)
        }
        setRanges(tv, ranges)
    }

    /// Cursor in der Zeile darüber oder darunter hinzufügen, gleiche Spalte.
    static func addSelection(above: Bool) {
        guard let tv = textView else { return }
        var ranges = currentRanges(tv)
        guard let edge = above ? ranges.first : ranges.last else { return }
        let ns = tv.string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: edge.location, length: 0))
        let column = edge.location - lineRange.location

        let targetLine: NSRange
        if above {
            guard lineRange.location > 0 else { return }
            targetLine = ns.lineRange(for: NSRange(location: lineRange.location - 1, length: 0))
        } else {
            guard NSMaxRange(lineRange) < ns.length else { return }
            targetLine = ns.lineRange(for: NSRange(location: NSMaxRange(lineRange), length: 0))
        }
        var lineEnd = NSMaxRange(targetLine)
        while lineEnd > targetLine.location, [10, 13].contains(ns.character(at: lineEnd - 1)) { lineEnd -= 1 }
        let start = min(targetLine.location + column, lineEnd)
        let length = min(edge.length, lineEnd - start)
        ranges.append(NSRange(location: start, length: max(length, 0)))
        setRanges(tv, ranges.sorted { $0.location < $1.location })
    }

    static func consolidateSelections() {
        guard let tv = textView, let last = currentRanges(tv).last else { return }
        setRanges(tv, [last])
    }

    /// Jede mehrzeilige Auswahl in eine Auswahl pro Zeile aufteilen.
    static func splitSelectionIntoLines() {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        var result: [NSRange] = []
        for range in currentRanges(tv) {
            guard range.length > 0 else { result.append(range); continue }
            var index = range.location
            while index < NSMaxRange(range) {
                let line = ns.lineRange(for: NSRange(location: index, length: 0))
                var end = min(NSMaxRange(line), NSMaxRange(range))
                while end > index, [10, 13].contains(ns.character(at: end - 1)) { end -= 1 }
                result.append(NSRange(location: index, length: end - index))
                index = NSMaxRange(line)
            }
        }
        setRanges(tv, result)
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
