import SwiftUI

/// Vergleichsansicht als Sheet: Zeilen mit + und − , Farben aus den Systemfarben.
struct DiffView: View {
    let request: DiffRequest
    @Environment(\.dismiss) private var dismiss
    @State private var onlyChanges = true
    @State private var lines: [DiffLine]?

    private var changeCount: Int { lines?.filter { $0.kind != .same }.count ?? 0 }

    /// Mit „Nur Änderungen“: drei Zeilen Umgebung um jede Änderung.
    private var visible: [DiffLine] {
        guard let lines else { return [] }
        guard onlyChanges else { return lines }
        var keep = Set<Int>()
        for (index, line) in lines.enumerated() where line.kind != .same {
            for k in max(0, index - 3)...min(lines.count - 1, index + 3) { keep.insert(k) }
        }
        return lines.enumerated().filter { keep.contains($0.offset) }.map(\.element)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(request.title).font(.headline).lineLimit(1)
                Spacer()
                Toggle(L("Nur Änderungen"), isOn: $onlyChanges).toggleStyle(.checkbox)
                Button(L("Fertig")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(12)
            Divider()

            if lines != nil {
                if changeCount == 0 {
                    ContentUnavailableView(L("Keine Unterschiede"), systemImage: "checkmark.circle")
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(visible) { line in row(line) }
                        }
                        .padding(.vertical, 4)
                    }
                }
            } else {
                ContentUnavailableView(L("Die Texte sind zu groß für den Vergleich."), systemImage: "exclamationmark.triangle")
            }

            Divider()
            HStack {
                Text(L("%d Zeilen geändert", changeCount)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("− \(request.oldName)   + \(request.newName)").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .frame(height: 24)
        }
        .frame(width: 820, height: 560)
        .task {
            lines = LineDiff.compute(old: LineDiff.lines(request.old), new: LineDiff.lines(request.new))
        }
    }

    private func row(_ line: DiffLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(line.oldNumber.map(String.init) ?? "").frame(width: 44, alignment: .trailing).foregroundStyle(.tertiary)
            Text(line.newNumber.map(String.init) ?? "").frame(width: 44, alignment: .trailing).foregroundStyle(.tertiary)
            Text(line.kind == .added ? "+" : (line.kind == .removed ? "−" : " ")).frame(width: 12)
            Text(line.text.isEmpty ? " " : line.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .font(.system(.body, design: .monospaced))
        .padding(.horizontal, 8)
        .background(line.kind == .added ? Color.green.opacity(0.18) : (line.kind == .removed ? Color.red.opacity(0.18) : Color.clear))
    }
}
