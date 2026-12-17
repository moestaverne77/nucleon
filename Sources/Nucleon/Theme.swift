import AppKit

/// Farbschemata nach dem Vorbild von Atoms Syntax-Themes. „Nucleon“ folgt dem System; weitere liegen als JSON
/// in `~/.nucleon/themes/` (Felder: name, dark, background, foreground, keyword, type, string, number, comment, function, constant, property).
struct Theme: Identifiable {
    let id: String
    let name: String
    let isDark: Bool?                 // nil = Systemdarstellung
    let background: NSColor?
    let foreground: NSColor?
    let colors: [TokenKind: NSColor]

    func color(for kind: TokenKind) -> NSColor { colors[kind] ?? kind.systemColor }

    static let system = Theme(id: "system", name: "Nucleon", isDark: nil, background: nil, foreground: nil, colors: [:])

    private static func hex(_ value: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    private static func make(_ id: String, _ name: String, dark: Bool, bg: UInt32, fg: UInt32,
                             keyword: UInt32, type: UInt32, string: UInt32, number: UInt32, comment: UInt32,
                             function: UInt32, constant: UInt32, property: UInt32) -> Theme {
        Theme(id: id, name: name, isDark: dark, background: hex(bg), foreground: hex(fg), colors: [
            .keyword: hex(keyword), .type: hex(type), .string: hex(string), .number: hex(number), .comment: hex(comment),
            .function: hex(function), .constant: hex(constant), .property: hex(property),
        ])
    }

    static let builtIn: [Theme] = [
        system,
        make("oneDark", "One Dark", dark: true, bg: 0x282C34, fg: 0xABB2BF, keyword: 0xC678DD, type: 0xE5C07B, string: 0x98C379,
             number: 0xD19A66, comment: 0x5C6370, function: 0x61AFEF, constant: 0xD19A66, property: 0xE06C75),
        make("oneLight", "One Light", dark: false, bg: 0xFAFAFA, fg: 0x383A42, keyword: 0xA626A4, type: 0xC18401, string: 0x50A14F,
             number: 0x986801, comment: 0xA0A1A7, function: 0x4078F2, constant: 0x986801, property: 0xE45649),
        make("solarizedDark", "Solarized Dark", dark: true, bg: 0x002B36, fg: 0x839496, keyword: 0x859900, type: 0xB58900, string: 0x2AA198,
             number: 0xD33682, comment: 0x586E75, function: 0x268BD2, constant: 0xCB4B16, property: 0x6C71C4),
    ]

    static var directory: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".nucleon/themes") }

    /// Eingebaute Themes plus die JSON-Dateien des Benutzers.
    static func all() -> [Theme] {
        var list = builtIn
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let bg = json["background"] as? String, let fg = json["foreground"] as? String,
                  let bgColor = parse(bg), let fgColor = parse(fg) else { continue }
            var colors: [TokenKind: NSColor] = [:]
            for kind in TokenKind.allCases {
                if let text = json[String(describing: kind)] as? String, let color = parse(text) { colors[kind] = color }
            }
            list.append(Theme(id: "user:" + file.deletingPathExtension().lastPathComponent,
                              name: (json["name"] as? String) ?? file.deletingPathExtension().lastPathComponent,
                              isDark: json["dark"] as? Bool, background: bgColor, foreground: fgColor, colors: colors))
        }
        return list
    }

    private static func parse(_ text: String) -> NSColor? {
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let value = UInt32(s, radix: 16) else { return nil }
        return hex(value)
    }

    private static var cached: Theme?
    private static var cachedID = ""

    static var current: Theme {
        let id = UserDefaults.standard.string(forKey: "colorTheme") ?? "system"
        if id != cachedID || cached == nil {
            cached = all().first { $0.id == id } ?? .system
            cachedID = id
        }
        return cached ?? .system
    }

    /// Setzt hell/dunkel für die ganze App, wenn das Theme es vorgibt.
    static func applyAppearance() {
        if let dark = current.isDark { NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua) }
        else { NSApp.appearance = nil }
    }
}
