import SwiftUI
import WebKit

/// Hilfefenster: links die Themen, rechts der Text. Sprache wie in der App eingestellt.
struct HelpView: View {
    @State private var selection: String? = HelpContent.topics.first?.id

    private var topic: HelpTopic {
        HelpContent.topics.first { $0.id == selection } ?? HelpContent.topics[0]
    }

    var body: some View {
        NavigationSplitView {
            List(HelpContent.topics, selection: $selection) { topic in
                Label(topic.title, systemImage: topic.symbol).tag(topic.id)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 280)
        } detail: {
            HelpWebView(markdown: topic.body)
        }
        .navigationTitle(L("Nucleon Hilfe"))
        .frame(minWidth: 720, minHeight: 460)
    }
}

/// Zeigt Markdown mit demselben Umsetzer wie die Vorschau (JavaScript aus, Links öffnen im Browser).
private struct HelpWebView: NSViewRepresentable {
    let markdown: String

    func makeCoordinator() -> MarkdownPreviewView.Coordinator { MarkdownPreviewView.Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = false
        configuration.defaultWebpagePreferences = preferences
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        web.setValue(false, forKey: "drawsBackground")
        return web
    }

    func updateNSView(_ web: WKWebView, context: Context) {
        let html = MarkdownRenderer.page(for: markdown)
        if html != context.coordinator.lastHTML {
            context.coordinator.lastHTML = html
            web.loadHTMLString(html, baseURL: nil)
        }
    }
}
