import AppKit

/// Zeilennummern und Git-Markierungen in der Randspalte des Editors.
final class LineNumberRuler: NSRulerView {
    private weak var textView: NSTextView?
    private let document: Document
    var showsMarks = true
    private var cachedLineCount: (revision: Int, length: Int, count: Int)?
    var fontSize: CGFloat = 11

    init(scrollView: NSScrollView, textView: NSTextView, document: Document) {
        self.textView = textView
        self.document = document
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = 44

        scrollView.contentView.postsBoundsChangedNotifications = true
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(refresh), name: NSView.boundsDidChangeNotification, object: scrollView.contentView)
        center.addObserver(self, selector: #selector(refresh), name: NSText.didChangeNotification, object: textView)
        center.addObserver(self, selector: #selector(refresh), name: .gitMarksChanged, object: document)
    }

    required init(coder: NSCoder) { fatalError("init(coder:) wird nicht benutzt") }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func refresh() { needsDisplay = true }

    // MARK: Faltung per Klick auf die Randspalte

    private var hovering: Int?
    private var tracking: NSTrackingArea?

    private func line(at point: NSPoint) -> Int? {
        guard let tv = textView, let layout = tv.layoutManager, let container = tv.textContainer else { return nil }
        let local = tv.convert(point, from: self)
        let origin = tv.textContainerOrigin
        let index = layout.characterIndex(for: NSPoint(x: 2, y: local.y - origin.y), in: container,
                                          fractionOfDistanceBetweenInsertionPoints: nil)
        let ns = tv.string as NSString
        guard index <= ns.length else { return nil }
        var number = 1
        var i = 0
        while i < min(index, ns.length) { if ns.character(at: i) == 10 { number += 1 }; i += 1 }
        return number
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseMoved(with event: NSEvent) {
        let new = line(at: convert(event.locationInWindow, from: nil))
        if new != hovering { hovering = new; needsDisplay = true }
    }

    override func mouseExited(with event: NSEvent) { hovering = nil; needsDisplay = true }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if point.x < 16, let number = line(at: point), let tv = textView as? FocusingTextView {
            tv.toggleFold(atLine: number)
            needsDisplay = true
        } else {
            super.mouseDown(with: event)
        }
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let tv = textView, let layout = tv.layoutManager, let container = tv.textContainer,
              let scroll = scrollView else { return }
        let ns = tv.string as NSString

        // Breite an die Stellenzahl anpassen.
        let totalLines: Int
        if let cache = cachedLineCount, cache.revision == document.revision, cache.length == ns.length {
            totalLines = cache.count
        } else {
            var count = 1
            for i in 0..<ns.length where ns.character(at: i) == 10 { count += 1 }
            cachedLineCount = (document.revision, ns.length, count)
            totalLines = count
        }
        let digits = String(totalLines).count
        let thickness = CGFloat(max(3, digits)) * (fontSize * 0.62) + 22
        if abs(ruleThickness - thickness) > 0.5 { ruleThickness = thickness }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: fontSize - 1, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]
        NSColor.separatorColor.setFill()
        NSRect(x: bounds.maxX - 0.5, y: rect.minY, width: 0.5, height: rect.height).fill()

        let origin = tv.textContainerOrigin
        let visible = scroll.contentView.bounds
        // Bei großen Dateien ist der sichtbare Bereich eventuell noch nicht gesetzt: jetzt erzwingen.
        layout.ensureLayout(forBoundingRect: visible, in: container)
        let glyphRange = layout.glyphRange(forBoundingRect: visible, in: container)
        let charRange = layout.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)

        let folds = (layout as? FoldingLayoutManager)?.folds ?? []
        let regions = (tv as? FocusingTextView)?.foldRegions() ?? []
        let foldable = Set(regions.map(\.headerLine))

        func draw(line: Int, fragment: NSRect) {
            let y = convert(NSPoint(x: 0, y: fragment.minY + origin.y), from: tv).y
            let label = "\(line)" as NSString
            let size = label.size(withAttributes: attributes)
            // Auf der Grundlinie des Textes ausrichten: der Zeilenabstand liegt unter der Zeile,
            // mittig zentrieren würde die Nummer gegenüber dem Text nach unten versetzen.
            let labelFont = attributes[.font] as? NSFont ?? NSFont.systemFont(ofSize: fontSize)
            let textAscender = tv.font?.ascender ?? labelFont.ascender
            label.draw(at: NSPoint(x: bounds.maxX - 8 - size.width, y: y + textAscender - labelFont.ascender),
                       withAttributes: attributes)
            // Falt-Pfeil: ▸ bei gefalteten, ▾ bei faltbaren Kopfzeilen.
            if foldable.contains(line) {
                let isFolded = regions.first { $0.headerLine == line }.map { folds.contains($0.hidden) } ?? false
                do {
                    let mark = (isFolded ? "▸" : "▾") as NSString
                    let markAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: fontSize + 2), .foregroundColor: (isFolded || hovering == line) ? NSColor.secondaryLabelColor : NSColor.tertiaryLabelColor.withAlphaComponent(0.5)]
                    let markSize = mark.size(withAttributes: markAttrs)
                    let textHeight = (tv.font?.ascender ?? 12) - (tv.font?.descender ?? -3)
                    mark.draw(at: NSPoint(x: 2, y: y + (textHeight - markSize.height) / 2), withAttributes: markAttrs)
                }
            }
            if showsMarks, let mark = document.gitMarks[line] {
                switch mark {
                case .added: NSColor.systemGreen.setFill()
                case .modified: NSColor.systemOrange.setFill()
                case .deleted: NSColor.systemRed.setFill()
                }
                let height = mark == .deleted ? 3 : fragment.height
                NSRect(x: 0, y: y, width: 3, height: height).fill()
            }
        }

        // Nummer der ersten sichtbaren Zeile bestimmen.
        var line = 1
        var cursor = 0
        while cursor < ns.length {
            let lr = ns.lineRange(for: NSRange(location: cursor, length: 0))
            if NSMaxRange(lr) <= charRange.location && NSMaxRange(lr) < ns.length { cursor = NSMaxRange(lr); line += 1 } else { break }
        }

        if ns.length > 0 {
            var index = ns.lineRange(for: NSRange(location: min(charRange.location, ns.length - 1), length: 0)).location
            while index < NSMaxRange(charRange) && index < ns.length {
                let lr = ns.lineRange(for: NSRange(location: index, length: 0))
                let glyph = layout.glyphIndexForCharacter(at: lr.location)
                let fragment = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                if !folds.contains(where: { NSLocationInRange(lr.location, $0) }) { draw(line: line, fragment: fragment) }
                index = NSMaxRange(lr)
                line += 1
            }
        }
        // Leere letzte Zeile (Text endet mit Zeilenumbruch oder ist leer).
        let extra = layout.extraLineFragmentRect
        if extra.height > 0 && NSMaxRange(charRange) >= ns.length {
            let total = totalLines
            draw(line: total, fragment: extra)
        }
    }
}
