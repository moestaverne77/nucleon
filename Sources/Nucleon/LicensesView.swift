import SwiftUI

/// Lizenzen und Danksagung: Texte der Werke Dritter (erzeugt aus den Lizenzdateien, siehe `scripts/make_notices.py`).
struct LicensesView: View {
    var body: some View {
        ScrollView {
            Text(Licenses.text)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .navigationTitle(L("Lizenzen"))
        .frame(minWidth: 640, minHeight: 420)
    }
}
