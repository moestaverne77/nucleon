import SwiftUI
import WebKit

/// Kleiner Markdown-Umsetzer für die Vorschau: Überschriften, Absätze, Listen, Zitate, Codeblöcke,
/// Trennlinien sowie fett, kursiv, durchgestrichen, Code und Links. Rohes HTML im Text wird maskiert.
enum MarkdownRenderer {
    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func replace(_ pattern: String, in text: String, with transform: ([String]) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        var result = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: result.length))
        for match in matches.reversed() {        // von hinten, damit die Positionen stimmen
            let groups = (0..<match.numberOfRanges).map { i -> String in
                let r = match.range(at: i)
                return r.location == NSNotFound ? "" : result.substring(with: r)
            }
            result = result.replacingCharacters(in: match.range, with: transform(groups)) as NSString
        }
        return result as String
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) else { return nil }
        return (0..<match.numberOfRanges).map { i in
            let r = match.range(at: i)
            return r.location == NSNotFound ? "" : (text as NSString).substring(with: r)
        }
    }

    static func inline(_ text: String) -> String {
        var s = escape(text)
        var codes: [String] = []
        s = replace("`([^`]+)`", in: s) { g in
            codes.append("<code>\(g[1])</code>")
            return "\u{1}\(codes.count - 1)\u{1}"
        }
        s = replace(#"!\[([^\]]*)\]\(([^)]*)\)"#, in: s) { g in "<em>[Bild: \(g[1])]</em>" }
        s = replace(#"\[([^\]]+)\]\(([^)\s]+)\)"#, in: s) { g in
            let href = g[2]
            let allowed = href.hasPrefix("http://") || href.hasPrefix("https://") || href.hasPrefix("mailto:")
            return allowed ? "<a href=\"\(href)\">\(g[1])</a>" : g[1]
        }
        s = replace(#"\*\*(.+?)\*\*"#, in: s) { g in "<strong>\(g[1])</strong>" }
        s = replace(#"__(.+?)__"#, in: s) { g in "<strong>\(g[1])</strong>" }
        s = replace(#"~~(.+?)~~"#, in: s) { g in "<del>\(g[1])</del>" }
        s = replace(#"\*(.+?)\*"#, in: s) { g in "<em>\(g[1])</em>" }
        s = replace(#"(?<![\w])_(.+?)_(?![\w])"#, in: s) { g in "<em>\(g[1])</em>" }
        s = replace("\u{1}(\\d+)\u{1}", in: s) { g in codes[Int(g[1]) ?? 0] }
        return s
    }

    static func body(_ markdown: String) -> String {
        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var out: [String] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var listTag: String?
        var inCode = false
        var code: [String] = []

        func flushParagraph() {
            if !paragraph.isEmpty { out.append("<p>" + inline(paragraph.joined(separator: " ")) + "</p>"); paragraph = [] }
        }
        func closeList() { if let tag = listTag { out.append("</\(tag)>"); listTag = nil } }
        func flushQuote() {
            if !quote.isEmpty { out.append("<blockquote>" + inline(quote.joined(separator: " ")) + "</blockquote>"); quote = [] }
        }
        func flushAll() { flushParagraph(); closeList(); flushQuote() }

        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            if inCode {
                if t.hasPrefix("```") {
                    out.append("<pre><code>" + escape(code.joined(separator: "\n")) + "</code></pre>")
                    code = []; inCode = false
                } else { code.append(line) }
                continue
            }
            if t.hasPrefix("```") { flushAll(); inCode = true; continue }
            if t.isEmpty { flushAll(); continue }

            if let g = firstMatch(#"^(#{1,6})\s+(.*?)\s*#*$"#, in: t) {
                flushAll()
                out.append("<h\(g[1].count)>\(inline(g[2]))</h\(g[1].count)>")
                continue
            }
            if firstMatch(#"^(-{3,}|\*{3,}|_{3,})$"#, in: t) != nil { flushAll(); out.append("<hr>"); continue }
            if t.hasPrefix(">") {
                flushParagraph(); closeList()
                quote.append(String(t.dropFirst()).trimmingCharacters(in: .whitespaces))
                continue
            }
            if let g = firstMatch(#"^([-*+]|\d+[.)])\s+(.*)$"#, in: t) {
                flushParagraph(); flushQuote()
                let tag = g[1].first.map { "-*+".contains($0) } ?? true ? "ul" : "ol"
                if listTag != tag { closeList(); out.append("<\(tag)>"); listTag = tag }
                var item = g[2]
                if item.hasPrefix("[ ] ") { item = "☐ " + item.dropFirst(4) }
                else if item.lowercased().hasPrefix("[x] ") { item = "☑ " + item.dropFirst(4) }
                out.append("<li>" + inline(item) + "</li>")
                continue
            }
            flushQuote(); closeList()
            paragraph.append(t)
        }
        if inCode { out.append("<pre><code>" + escape(code.joined(separator: "\n")) + "</code></pre>") }
        flushAll()
        return out.joined(separator: "\n")
    }

    static func page(for markdown: String) -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="color-scheme" content="light dark">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
        <style>
        body { font: 14px/1.6 -apple-system, system-ui, sans-serif; margin: 16px 24px 40px; color: CanvasText; background: transparent; }
        h1, h2 { border-bottom: 1px solid rgba(128,128,128,.35); padding-bottom: .25em; }
        code { font: 12.5px ui-monospace, Menlo, monospace; background: rgba(128,128,128,.18); padding: 1px 5px; border-radius: 4px; }
        pre { background: rgba(128,128,128,.14); padding: 10px 12px; border-radius: 6px; overflow-x: auto; }
        pre code { background: none; padding: 0; }
        blockquote { margin: 0; padding: 0 1em; border-left: 3px solid rgba(128,128,128,.5); color: GrayText; }
        a { color: LinkText; } hr { border: 0; border-top: 1px solid rgba(128,128,128,.35); }
        </style></head><body>
        \(body(markdown))
        </body></html>
        """
    }
}

/// Vorschau-Ansicht. JavaScript ist abgeschaltet, Links öffnen im Browser.
struct MarkdownPreviewView: NSViewRepresentable {
    let document: Document
    /// Ändert sich bei jeder Textänderung und löst dadurch ein Neuzeichnen aus.
    let revision: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = false
        configuration.defaultWebpagePreferences = preferences
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        web.setValue(false, forKey: "drawsBackground")   // transparent, passt sich dem Fenster an
        web.setAccessibilityLabel(L("Markdown-Vorschau"))
        return web
    }

    func updateNSView(_ web: WKWebView, context: Context) {
        let html = MarkdownRenderer.page(for: document.text)
        if html != context.coordinator.lastHTML {
            context.coordinator.lastHTML = html
            web.loadHTMLString(html, baseURL: nil)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastHTML = ""

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                if ["http", "https", "mailto"].contains(url.scheme ?? "") { NSWorkspace.shared.open(url) }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
