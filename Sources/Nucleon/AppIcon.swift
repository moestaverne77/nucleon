import AppKit

/// Zeichnet das App-Icon zur Laufzeit (Dock während `swift run`, About-Fenster).
/// Dieselbe Geometrie erzeugt `scripts/make_icon.py` als PNG für den Asset-Katalog in Xcode.
enum AppIcon {
    static func image(size: CGFloat = 512) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            // Systemgröße: Icon füllt ~82 % der Fläche, Rest ist Rand für den Schatten.
            let body = rect.insetBy(dx: rect.width * 0.09, dy: rect.height * 0.09)
            let shape = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)

            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
            shadow.shadowBlurRadius = rect.width * 0.03
            shadow.shadowOffset = NSSize(width: 0, height: -rect.width * 0.012)
            shadow.set()
            NSColor.black.setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()

            NSGradient(colors: [
                NSColor(srgbRed: 0.10, green: 0.62, blue: 0.62, alpha: 1),
                NSColor(srgbRed: 0.16, green: 0.22, blue: 0.56, alpha: 1),
            ])?.draw(in: shape, angle: -70)

            // Kern und drei Bahnen.
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let orbitW = body.width * 0.74, orbitH = body.width * 0.28
            NSColor.white.withAlphaComponent(0.92).setStroke()
            for angle in [0.0, 60.0, 120.0] {
                let orbit = NSBezierPath(ovalIn: NSRect(x: -orbitW / 2, y: -orbitH / 2, width: orbitW, height: orbitH))
                var transform = AffineTransform(translationByX: center.x, byY: center.y)
                transform.rotate(byDegrees: angle)
                orbit.transform(using: transform)
                orbit.lineWidth = body.width * 0.022
                orbit.stroke()
            }
            let r = body.width * 0.085
            NSColor.white.setFill()
            NSBezierPath(ovalIn: NSRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)).fill()
            return true
        }
    }
}
