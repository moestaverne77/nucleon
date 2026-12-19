import AppKit

/// Layout-Manager, der gefaltete Bereiche ausblendet (die Zeichen bekommen keine Glyphen).
final class FoldingLayoutManager: NSLayoutManager {
    var folds: [NSRange] = []

    override func setGlyphs(_ glyphs: UnsafePointer<CGGlyph>,
                            properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
                            characterIndexes charIndexes: UnsafePointer<Int>,
                            font aFont: NSFont,
                            forGlyphRange glyphRange: NSRange) {
        guard !folds.isEmpty else {
            super.setGlyphs(glyphs, properties: props, characterIndexes: charIndexes, font: aFont, forGlyphRange: glyphRange)
            return
        }
        var modified = Array(UnsafeBufferPointer(start: props, count: glyphRange.length))
        for i in 0..<glyphRange.length {
            let index = charIndexes[i]
            if folds.contains(where: { NSLocationInRange(index, $0) }) { modified[i] = .null }
        }
        modified.withUnsafeBufferPointer { buffer in
            super.setGlyphs(glyphs, properties: buffer.baseAddress!, characterIndexes: charIndexes, font: aFont, forGlyphRange: glyphRange)
        }
    }

    func isHidden(_ location: Int) -> Bool { folds.contains { NSLocationInRange(location, $0) } }

    func refreshFolds() {
        let length = textStorage?.length ?? 0
        let all = NSRange(location: 0, length: length)
        invalidateGlyphs(forCharacterRange: all, changeInLength: 0, actualCharacterRange: nil)
        invalidateLayout(forCharacterRange: all, actualCharacterRange: nil)
    }
}

/// Eine faltbare Stelle: die Kopfzeile bleibt sichtbar, `hidden` verschwindet.
struct FoldRegion {
    let headerLine: Int          // 1-basiert
    let headerRange: NSRange     // Zeile der Überschrift (ohne Zeilenumbruch)
    let hidden: NSRange
}

enum FoldIndex {
    /// Faltung nach Einrückung (Atoms Standard, wenn eine Sprache keine eigenen Regeln hat).
    static func regions(in text: String, tabLength: Int) -> [FoldRegion] {
        let ns = text as NSString
        var starts: [Int] = [], ends: [Int] = [], indents: [Int] = []
        var blank: [Bool] = []
        var pos = 0
        while pos < ns.length {
            var lineEnd = 0, contentsEnd = 0
            ns.getLineStart(nil, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: pos, length: 0))
            var indent = 0
            var i = pos
            while i < contentsEnd {
                let c = ns.character(at: i)
                if c == 32 { indent += 1 } else if c == 9 { indent += tabLength } else { break }
                i += 1
            }
            starts.append(pos); ends.append(contentsEnd); indents.append(indent); blank.append(i >= contentsEnd)
            pos = lineEnd
        }
        var regions: [FoldRegion] = []
        let n = starts.count
        var i = 0
        while i < n {
            defer { i += 1 }
            if blank[i] { continue }
            var j = i + 1
            while j < n && blank[j] { j += 1 }
            guard j < n, indents[j] > indents[i] else { continue }
            var last = j
            var m = j + 1
            while m < n {
                if !blank[m] {
                    if indents[m] > indents[i] { last = m } else { break }
                }
                m += 1
            }
            regions.append(FoldRegion(headerLine: i + 1,
                                      headerRange: NSRange(location: starts[i], length: ends[i] - starts[i]),
                                      hidden: NSRange(location: ends[i], length: ends[last] - ends[i])))
        }
        return regions
    }
}

/// Der Editor: meldet seinen Bereich als fokussiert und bringt Atoms Bearbeitungsverhalten mit
/// (Tabs, automatische Einrückung, Klammern, Snippets, Wrap-Guide, Faltung).
final class FocusingTextView: NSTextView {
    var onFocus: (() -> Void)?
    var paneID: UUID?
    var snippetExtension = ""
    private var session: SnippetSession?

    var showsInvisibles = false { didSet { if oldValue != showsInvisibles { needsDisplay = true } } }
    var wrapGuideColumn = 0 { didSet { if oldValue != wrapGuideColumn { needsDisplay = true } } }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { onFocus?() }
        return accepted
    }

    // MARK: Hilfen

    private var foldingLayout: FoldingLayoutManager? { layoutManager as? FoldingLayoutManager }

    private func replace(_ range: NSRange, with string: String, select: NSRange? = nil) {
        guard shouldChangeText(in: range, replacementString: string) else { return }
        textStorage?.replaceCharacters(in: range, with: string)
        didChangeText()
        if let select { setSelectedRange(select) }
    }

    // MARK: Mehrere Cursor
    // NSTextView fasst mehrere leere Auswahlen zu einer zusammen. Deshalb hält die Ansicht zusätzliche Cursor selbst
    // (`extraCarets`), zeichnet sie und bearbeitet an allen Stellen zugleich.

    var extraCarets: [Int] = []
    private var internalSelection = false
    private var inMultiEdit = false

    /// Alle Auswahlbereiche samt zusätzlichen Cursorn, nach Position sortiert.
    var allRanges: [NSRange] {
        (selectedRanges.map(\.rangeValue) + extraCarets.map { NSRange(location: $0, length: 0) })
            .sorted { $0.location < $1.location }
    }

    /// Setzt mehrere Bereiche; sind alle leer, werden sie als eigene Cursor geführt.
    func setMultiSelection(_ ranges: [NSRange]) {
        guard let last = ranges.last else { return }
        internalSelection = true
        defer { internalSelection = false; needsDisplay = true }
        if ranges.count > 1, ranges.allSatisfy({ $0.length == 0 }) {
            setSelectedRanges([NSValue(range: last)], affinity: .downstream, stillSelecting: false)
            extraCarets = ranges.dropLast().map(\.location)
        } else {
            extraCarets = []
            setSelectedRanges(ranges.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
        }
        scrollRangeToVisible(last)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        if !internalSelection, !extraCarets.isEmpty { extraCarets = []; needsDisplay = true }
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if !currentFolds.isEmpty { ranges.forEach { unfoldIntersecting($0.rangeValue) } }
    }

    override func setSelectedRange(_ charRange: NSRange, affinity: NSSelectionAffinity, stillSelecting: Bool) {
        if !internalSelection, !extraCarets.isEmpty { extraCarets = []; needsDisplay = true }
        super.setSelectedRange(charRange, affinity: affinity, stillSelecting: stillSelecting)
        unfoldIntersecting(charRange)
    }

    override func didChangeText() {
        if !inMultiEdit, !extraCarets.isEmpty { extraCarets = [] }      // z. B. Rückgängig: Cursor-Positionen stimmen nicht mehr
        super.didChangeText()
        if relayoutAfterEdit {
            relayoutAfterEdit = false
            relayoutNow()
            DispatchQueue.main.async { [weak self] in self?.relayoutNow() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.relayoutNow() }
        }
    }

    private func drawExtraCarets() {
        guard !extraCarets.isEmpty, let layout = layoutManager, let container = textContainer, let font else { return }
        let length = (string as NSString).length
        let origin = textContainerOrigin
        (insertionPointColor).setFill()
        for location in extraCarets where location <= length {
            var x: CGFloat
            var y: CGFloat
            if length == 0 {
                x = 0; y = 0
            } else if location < length {
                let glyph = layout.glyphIndexForCharacter(at: location)
                let frag = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                x = layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container).minX
                y = frag.minY
            } else {
                let glyph = layout.glyphIndexForCharacter(at: length - 1)
                let frag = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                let box = layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
                let endsLine = (string as NSString).character(at: length - 1) == 10
                x = endsLine ? 0 : box.maxX
                y = endsLine ? layout.extraLineFragmentRect.minY : frag.minY
            }
            NSRect(x: (x + origin.x).rounded(), y: y + origin.y, width: 1.5, height: font.ascender - font.descender).fill()
        }
    }

    /// Bearbeitet alle Auswahlbereiche auf einmal (Mehrfachauswahl); `edit` liefert je Bereich, was durch was ersetzt wird.
    /// NSTextView tippt bei mehreren Bereichen nicht zuverlässig in alle, deshalb machen wir es selbst.
    private func editAllRanges(_ edit: (NSRange) -> (range: NSRange, text: String)) {
        guard let storage = textStorage else { return }
        let source = allRanges
        var edits: [(range: NSRange, text: String)] = []
        for range in source {
            var e = edit(range)
            if let last = edits.last, e.range.location < NSMaxRange(last.range) {      // überlappt (z. B. zwei nebeneinander)
                let cut = NSMaxRange(last.range) - e.range.location
                e.range = NSRange(location: NSMaxRange(last.range), length: max(0, e.range.length - cut))
            }
            edits.append(e)
        }
        guard shouldChangeText(inRanges: edits.map { NSValue(range: $0.range) }, replacementStrings: edits.map(\.text)) else { return }
        var delta = 0
        var carets: [NSRange] = []
        inMultiEdit = true
        defer { inMultiEdit = false }
        storage.beginEditing()
        for e in edits {
            let target = NSRange(location: e.range.location + delta, length: e.range.length)
            storage.replaceCharacters(in: target, with: e.text)
            let length = (e.text as NSString).length
            carets.append(NSRange(location: target.location + length, length: 0))
            delta += length - e.range.length
        }
        storage.endEditing()
        didChangeText()
        setMultiSelection(carets)
    }

    private var indentUnit: String {
        Prefs.usesSoftTabs(in: string) ? String(repeating: " ", count: Prefs.tabLength) : "\t"
    }

    private func character(at index: Int) -> Character? {
        let ns = string as NSString
        guard index >= 0, index < ns.length else { return nil }
        return Character(UnicodeScalar(ns.character(at: index)) ?? " ")
    }

    // MARK: Tab, Einrücken, Snippets

    override func insertTab(_ sender: Any?) {
        if let current = session {
            if !current.advance() { session = nil }
            return
        }
        guard selectedRanges.count == 1 else { super.insertTab(sender); return }
        let range = selectedRange()
        if range.length > 0 { shiftLines(outdent: false); return }
        if tryExpandSnippet() { return }
        if Prefs.usesSoftTabs(in: string) {
            let lineStart = (string as NSString).lineRange(for: NSRange(location: range.location, length: 0)).location
            let width = Prefs.tabLength
            super.insertText(String(repeating: " ", count: width - (range.location - lineStart) % width), replacementRange: range)
        } else {
            super.insertText("\t", replacementRange: range)
        }
    }

    override func insertBacktab(_ sender: Any?) { shiftLines(outdent: true) }

    private func shiftLines(outdent: Bool) {
        let ns = string as NSString
        let selection = selectedRange()
        let block = ns.lineRange(for: selection)
        var lines: [String] = []
        ns.enumerateSubstrings(in: block, options: [.byLines, .substringNotRequired]) { _, _, enclosing, _ in
            lines.append(ns.substring(with: enclosing))
        }
        let unit = indentUnit
        let width = Prefs.tabLength
        let shifted = lines.map { line -> String in
            if !outdent { return line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? line : unit + line }
            if line.hasPrefix("\t") { return String(line.dropFirst()) }
            var removed = 0
            var rest = Substring(line)
            while removed < width, rest.first == " " { rest = rest.dropFirst(); removed += 1 }
            return String(rest)
        }
        let text = shifted.joined()
        replace(block, with: text, select: NSRange(location: block.location, length: (text as NSString).length))
    }

    private func tryExpandSnippet() -> Bool {
        let ns = string as NSString
        let caret = selectedRange().location
        let lineStart = ns.lineRange(for: NSRange(location: caret, length: 0)).location
        let before = ns.substring(with: NSRange(location: lineStart, length: caret - lineStart))
        let run = String(before.reversed().prefix { !$0.isWhitespace }.reversed())
        guard !run.isEmpty else { return false }
        let word = String(run.reversed().prefix { $0.isLetter || $0.isNumber || $0 == "_" }.reversed())
        let snippets = SnippetLibrary.snippets(forExtension: snippetExtension)
        guard let match = snippets.first(where: { $0.prefix == run }) ?? snippets.first(where: { $0.prefix == word }) else { return false }
        let used = snippets.first(where: { $0.prefix == run }) != nil ? run : word
        let range = NSRange(location: caret - (used as NSString).length, length: (used as NSString).length)
        expand(match, replacing: range)
        return true
    }

    /// Fügt ein Snippet an Stelle von `range` ein (Kürzel + Tab oder Auswahl aus der Palette).
    func expand(_ snippet: Snippet, replacing range: NSRange) {
        let ns = string as NSString
        let lineStart = ns.lineRange(for: NSRange(location: range.location, length: 0)).location
        let before = ns.substring(with: NSRange(location: lineStart, length: range.location - lineStart))
        let indent = String(before.prefix { $0 == " " || $0 == "\t" })
        let selected = range.length > 0 ? ns.substring(with: range) : ""
        let parsed = SnippetParser.parse(snippet.body, indent: indent, unit: indentUnit, selection: selected)
        guard shouldChangeText(in: range, replacementString: parsed.text) else { return }
        textStorage?.replaceCharacters(in: range, with: parsed.text)
        didChangeText()
        let newSession = SnippetSession(parsed: parsed, origin: range.location, textView: self)
        if newSession.advance() { session = newSession } else { session = nil }
    }

    override func mouseDown(with event: NSEvent) { session = nil; super.mouseDown(with: event) }
    override func cancelOperation(_ sender: Any?) {
        if session != nil { session = nil } else { super.cancelOperation(sender) }
    }

    // MARK: Neue Zeile: Einrückung übernehmen

    override func insertNewline(_ sender: Any?) {
        if allRanges.count > 1 {
            let ns = string as NSString
            editAllRanges { range in
                let lineStart = ns.lineRange(for: NSRange(location: range.location, length: 0)).location
                let prefix = ns.substring(with: NSRange(location: lineStart, length: range.location - lineStart))
                return (range, "\n" + String(prefix.prefix { $0 == " " || $0 == "\t" }))
            }
            return
        }
        guard Prefs.bool("editorAutoIndent"), selectedRanges.count == 1 else { super.insertNewline(sender); return }
        let ns = string as NSString
        let sel = selectedRange()
        let lineStart = ns.lineRange(for: NSRange(location: sel.location, length: 0)).location
        let prefix = ns.substring(with: NSRange(location: lineStart, length: sel.location - lineStart))
        let indent = String(prefix.prefix { $0 == " " || $0 == "\t" })
        let opens = prefix.last.map { "({[".contains($0) } ?? false
        let closes = character(at: NSMaxRange(sel)).map { ")}]".contains($0) } ?? false
        let opensBlock = opens || (snippetExtension == "py" && prefix.last == ":")
        if opens && closes {
            // Zwischen {|} → zwei Zeilen, Cursor eingerückt in der Mitte.
            let inner = "\n" + indent + indentUnit
            let text = inner + "\n" + indent
            replace(sel, with: text, select: NSRange(location: sel.location + (inner as NSString).length, length: 0))
        } else if opensBlock {
            super.insertText("\n" + indent + indentUnit, replacementRange: sel)
        } else {
            super.insertText("\n" + indent, replacementRange: sel)
        }
    }

    // MARK: Klammern und Anführungszeichen (bracket-matcher)

    // MARK: Wörter vorschlagen (autocomplete-plus)

    /// Ist `true`, solange die automatisch ausgelöste Liste aufgebaut wird: dann nur Wörter aus dem Dokument, keine Wörterbuchwörter.
    var suggestingAutomatically = false
    private var suggestWork: DispatchWorkItem?

    private func scheduleSuggest(afterTyping typed: String) {
        suggestWork?.cancel()
        guard Prefs.bool("autoSuggest"), typed.count == 1, let c = typed.unicodeScalars.first,
              CharacterSet.alphanumerics.contains(c) || c == "_",
              allRanges.count == 1, selectedRange().length == 0, session == nil else { return }
        let caret = selectedRange().location
        let ns = string as NSString
        // Nur am Ende eines Wortes, mit mindestens drei Zeichen davor.
        if caret < ns.length, let next = Optional(ns.character(at: caret)), let u = Unicode.Scalar(next),
           CharacterSet.alphanumerics.contains(u) || u == "_" { return }
        var start = caret
        while start > 0, let u = Unicode.Scalar(ns.character(at: start - 1)),
              CharacterSet.alphanumerics.contains(u) || u == "_" { start -= 1 }
        guard caret - start >= 3 else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.selectedRange().location == caret, self.window?.firstResponder === self else { return }
            self.suggestingAutomatically = true
            self.complete(nil)
            self.suggestingAutomatically = false
        }
        suggestWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        let typedText = replacementRange.location == NSNotFound
            ? ((insertString as? String) ?? (insertString as? NSAttributedString)?.string) : nil
        defer { if let typedText { scheduleSuggest(afterTyping: typedText) } }
        if allRanges.count > 1, replacementRange.location == NSNotFound,
           let typed = (insertString as? String) ?? (insertString as? NSAttributedString)?.string {
            editAllRanges { ($0, typed) }
            return
        }
        guard selectedRanges.count == 1, replacementRange.location == NSNotFound,
              let typed = (insertString as? String) ?? (insertString as? NSAttributedString)?.string,
              typed.count == 1, let c = typed.first else {
            super.insertText(insertString, replacementRange: replacementRange); return
        }
        let sel = selectedRange()
        let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}"]
        let quotes: Set<Character> = ["\"", "'", "`"]
        let next = character(at: NSMaxRange(sel))
        let prev = character(at: sel.location - 1)
        let boundary = next == nil || next!.isWhitespace || ")]}>,;".contains(next!)

        if Prefs.bool("autocompleteBrackets") {
            if let close = pairs[c] {
                if sel.length > 0, Prefs.bool("wrapSelectionsInBrackets") {
                    let inner = (string as NSString).substring(with: sel)
                    replace(sel, with: String(c) + inner + String(close),
                            select: NSRange(location: sel.location + 1, length: sel.length))
                    return
                }
                if sel.length == 0, boundary {
                    replace(sel, with: String(c) + String(close), select: NSRange(location: sel.location + 1, length: 0))
                    return
                }
            }
            if ")]}".contains(c), sel.length == 0, next == c {
                setSelectedRange(NSRange(location: sel.location + 1, length: 0)); return
            }
        }
        if Prefs.bool("autocompleteSmartQuotes"), quotes.contains(c) {
            if sel.length > 0 {
                let inner = (string as NSString).substring(with: sel)
                replace(sel, with: String(c) + inner + String(c), select: NSRange(location: sel.location + 1, length: sel.length))
                return
            }
            if next == c { setSelectedRange(NSRange(location: sel.location + 1, length: 0)); return }
            let afterWord = prev.map { $0.isLetter || $0.isNumber || $0 == "\\" } ?? false
            if !afterWord, boundary {
                replace(sel, with: String(c) + String(c), select: NSRange(location: sel.location + 1, length: 0))
                return
            }
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    override func deleteBackward(_ sender: Any?) {
        if allRanges.count > 1 {
            editAllRanges { range in
                if range.length > 0 || range.location == 0 { return (range, "") }
                return (NSRange(location: range.location - 1, length: 1), "")
            }
            return
        }
        let sel = selectedRange()
        if Prefs.bool("autocompleteBrackets"), selectedRanges.count == 1, sel.length == 0,
           let prev = character(at: sel.location - 1), let next = character(at: sel.location) {
            let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}", "\"": "\"", "'": "'", "`": "`"]
            if pairs[prev] == next {
                replace(NSRange(location: sel.location - 1, length: 2), with: "", select: NSRange(location: sel.location - 1, length: 0))
                return
            }
        }
        super.deleteBackward(sender)
    }

    // MARK: Wrap-Guide und Faltungsmarken

    /// Leerzeichen (·), Tabulatoren (→) und Zeilenenden (¬) in gedämpfter Textfarbe.
    private func drawInvisibles(in dirtyRect: NSRect) {
        guard showsInvisibles, let layout = layoutManager, let container = textContainer, let font else { return }
        let origin = textContainerOrigin
        let local = dirtyRect.offsetBy(dx: -origin.x, dy: -origin.y)
        let glyphs = layout.glyphRange(forBoundingRect: local, in: container)
        let chars = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let ns = string as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: insertionPointColor.withAlphaComponent(0.45),
        ]
        var index = chars.location
        while index < NSMaxRange(chars) && index < ns.length {
            let c = ns.character(at: index)
            let mark: String?
            switch c {
            case 32: mark = "·"
            case 9: mark = "→"
            case 10: mark = "¬"
            case 0xA0: mark = "°"
            default: mark = nil
            }
            if let mark, foldingLayout?.isHidden(index) != true {
                let glyph = layout.glyphIndexForCharacter(at: index)
                let frag = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                let used = layout.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
                // Start und Ende des Zeichens aus den Glyphenpositionen: ein Tabulator hat sonst oft kein brauchbares Rechteck.
                let startX = frag.minX + layout.location(forGlyphAt: glyph).x
                var endX = used.maxX
                if c != 10, glyph + 1 < layout.numberOfGlyphs {
                    let nextFrag = layout.lineFragmentRect(forGlyphAt: glyph + 1, effectiveRange: nil)
                    if nextFrag == frag { endX = frag.minX + layout.location(forGlyphAt: glyph + 1).x }
                }
                let size = (mark as NSString).size(withAttributes: attributes)
                let x = c == 10 ? used.maxX : startX + max(0, (endX - startX - size.width) / 2)
                (mark as NSString).draw(at: NSPoint(x: x + origin.x, y: frag.minY + origin.y + (font.ascender - font.descender - size.height) / 2),
                                        withAttributes: attributes)
            }
            index += 1
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawInvisibles(in: dirtyRect)
        drawExtraCarets()
        if wrapGuideColumn > 0, let font {
            let advance = ("M" as NSString).size(withAttributes: [.font: font]).width
            let x = textContainerInset.width + (textContainer?.lineFragmentPadding ?? 5) + advance * CGFloat(wrapGuideColumn)
            NSColor.separatorColor.withAlphaComponent(0.5).setFill()
            NSRect(x: x.rounded(), y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()
        }
        // Hinter gefalteten Kopfzeilen erscheint „⋯“.
        if let layout = foldingLayout, !layout.folds.isEmpty, let font {
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.secondaryLabelColor]
            for fold in layout.folds where fold.location > 0 {
                let glyph = layout.glyphIndexForCharacter(at: fold.location - 1)
                let rect = layout.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
                let origin = textContainerOrigin
                let point = NSPoint(x: rect.maxX + origin.x + 4, y: rect.minY + origin.y)
                if point.y + rect.height >= dirtyRect.minY && point.y <= dirtyRect.maxY {
                    ("⋯" as NSString).draw(at: point, withAttributes: attrs)
                }
            }
        }
    }

    // MARK: Faltung (Atoms Befehle „Fold“, „Unfold“, „Fold All“, „Unfold All“)

    func foldRegions() -> [FoldRegion] {
        guard (textStorage?.length ?? 0) < 400_000 else { return [] }
        return FoldIndex.regions(in: string, tabLength: Prefs.tabLength)
    }

    private func applyFolds(_ folds: [NSRange]) {
        guard let layout = foldingLayout else { return }
        layout.folds = folds.sorted { $0.location < $1.location }
        layout.refreshFolds()
        // Steht der Cursor in einem gefalteten Bereich, wandert er in die Kopfzeile.
        let caret = selectedRange().location
        if let hit = folds.first(where: { NSLocationInRange(caret, $0) }) { setSelectedRange(NSRange(location: hit.location, length: 0)) }
        needsDisplay = true
        enclosingScrollView?.verticalRulerView?.needsDisplay = true
    }

    var currentFolds: [NSRange] { foldingLayout?.folds ?? [] }

    /// Faltet auf, was von `range` berührt wird: Eine Auswahl oder Änderung mitten in verborgenem Text
    /// (Suche, die dort trifft; Tippen) soll sichtbar sein und nichts Unsichtbares verändern.
    private func unfoldIntersecting(_ range: NSRange, editing: Bool = false) {
        let folds = currentFolds
        guard !folds.isEmpty else { return }
        let remaining = folds.filter { fold in
            if range.length > 0 { return NSIntersectionRange(fold, range).length == 0 }
            // Der Cursor am Ende der Kopfzeile (= Anfang des verborgenen Bereichs) darf stehen bleiben;
            // wer dort tippt, ändert aber den Block selbst und sieht ihn deshalb wieder.
            // Ein Klick ans Zeilenende der gefalteten Kopfzeile setzt den Cursor oft ans *Ende* des verborgenen Blocks
            // (er steht optisch hinter „{“, liegt im Text aber hinter dem letzten verborgenen Zeichen): auch dort aufklappen.
            let lower = editing ? fold.location : fold.location + 1
            let upper = editing ? NSMaxRange(fold) : NSMaxRange(fold) - 1
            return !(range.location >= lower && range.location <= upper)
        }
        if remaining.count != folds.count {
            applyFolds(remaining)
            if editing { relayoutAfterEdit = true }
        }
    }

    /// Nach dem Aufklappen durch eine Eingabe wird das ganze Layout noch einmal frisch aufgebaut,
    /// damit keine veralteten „verborgenen“ Zeilen zurückbleiben.
    private var relayoutAfterEdit = false

    private func relayoutNow() {
        guard let layout = foldingLayout else { return }
        layout.refreshFolds()
        needsDisplay = true
        enclosingScrollView?.verticalRulerView?.needsDisplay = true
    }

    /// Vor jeder Eingabe: berührt der Cursor einen gefalteten Block, wird zuerst aufgefaltet und das Layout fertig gemacht.
    /// So läuft die eigentliche Änderung auf einem stabilen Layout und nicht mitten in dessen Umbau.
    private func prepareForEdit() {
        guard !currentFolds.isEmpty else { return }
        selectedRanges.forEach { unfoldIntersecting($0.rangeValue, editing: true) }
        if let layout = layoutManager, let container = textContainer {
            layout.ensureGlyphs(forCharacterRange: NSRange(location: 0, length: (string as NSString).length))
            layout.ensureLayout(for: container)
        }
    }

    override func keyDown(with event: NSEvent) {
        if !currentFolds.isEmpty {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if !flags.contains(.command), !flags.contains(.control) {
                let editKeys: Set<UInt16> = [51, 117, 36, 76, 48]          // Rücktaste, Entf, Return, Enter, Tab
                let scalar = event.characters?.unicodeScalars.first?.value ?? 0
                let printable = scalar >= 0x20 && !(0xF700...0xF8FF).contains(scalar) && scalar != 0x7F
                if editKeys.contains(event.keyCode) || printable { prepareForEdit() }
            }
        }
        super.keyDown(with: event)
    }

    override func paste(_ sender: Any?) { prepareForEdit(); super.paste(sender) }
    override func cut(_ sender: Any?) { prepareForEdit(); super.cut(sender) }
    override func delete(_ sender: Any?) { prepareForEdit(); super.delete(sender) }

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        unfoldIntersecting(affectedCharRange, editing: true)
        return super.shouldChangeText(in: affectedCharRange, replacementString: replacementString)
    }

    override func shouldChangeText(inRanges affectedRanges: [NSValue], replacementStrings: [String]?) -> Bool {
        affectedRanges.forEach { unfoldIntersecting($0.rangeValue, editing: true) }
        return super.shouldChangeText(inRanges: affectedRanges, replacementStrings: replacementStrings)
    }

    func toggleFold(atLine line: Int) {
        guard let region = foldRegions().first(where: { $0.headerLine == line }) else { return }
        var folds = currentFolds
        if let index = folds.firstIndex(of: region.hidden) { folds.remove(at: index) } else { folds.append(region.hidden) }
        applyFolds(folds)
    }

    func foldAtCaret() {
        let caret = selectedRange().location
        let regions = foldRegions()
        let folds = currentFolds
        // Innerste Region, die den Cursor enthält (Kopfzeile oder Inhalt) und noch nicht gefaltet ist.
        let candidates = regions.filter {
            (NSLocationInRange(caret, $0.headerRange) || caret == NSMaxRange($0.headerRange) || NSLocationInRange(caret, $0.hidden))
                && !folds.contains($0.hidden)
        }
        guard let best = candidates.max(by: { $0.headerRange.location < $1.headerRange.location }) else { return }
        applyFolds(folds + [best.hidden])
    }

    func unfoldAtCaret() {
        let caret = selectedRange().location
        let ns = string as NSString
        let line = ns.lineRange(for: NSRange(location: min(caret, ns.length), length: 0))
        var folds = currentFolds
        let hit = folds.filter { $0.location >= line.location && $0.location <= NSMaxRange(line) }
        if hit.isEmpty { return }
        folds.removeAll { f in hit.contains(f) }
        applyFolds(folds)
    }

    func foldAll() { applyFolds(foldRegions().map(\.hidden)) }
    func unfoldAll() { applyFolds([]) }

    /// Atoms „Fold Level N“: alle Regionen, die genau N Ebenen tief liegen.
    func fold(level: Int) {
        let regions = foldRegions()
        let chosen = regions.filter { region in
            regions.filter { NSLocationInRange(region.headerRange.location, $0.hidden) }.count == level - 1
        }
        applyFolds(chosen.map(\.hidden))
    }

    /// Nach einer Textänderung die gefalteten Bereiche mitziehen (oder aufheben, wenn die Änderung sie trifft).
    func adjustFolds(editedRange: NSRange, delta: Int) {
        guard let layout = foldingLayout, !layout.folds.isEmpty else { return }
        let oldEnd = NSMaxRange(editedRange) - delta
        var result: [NSRange] = []
        for fold in layout.folds {
            if editedRange.location >= NSMaxRange(fold) { result.append(fold) }
            else if oldEnd <= fold.location { result.append(NSRange(location: fold.location + delta, length: fold.length)) }
        }
        layout.folds = result
        DispatchQueue.main.async { [weak self] in
            layout.refreshFolds()
            self?.needsDisplay = true
        }
    }
}
