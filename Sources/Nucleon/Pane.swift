import Foundation
import Observation

/// Ein Editorbereich mit eigener Tab-Leiste. Dokumente können in mehreren Bereichen zugleich liegen.
@Observable
final class Pane: Identifiable {
    let id = UUID()
    var documents: [Document] = []
    var activeID: Document.ID?
    /// Cursor der Ansicht dieses Bereichs (jeder Bereich hat seine eigene Statusleiste).
    var cursor = CursorInfo()
    /// Zeigt statt des Editors die Markdown-Vorschau des aktiven Dokuments.
    var showsPreview = false

    var active: Document? { documents.first { $0.id == activeID } }
}

/// Baum der Bereiche: ein Blatt (ein Bereich) oder eine Teilung mit mehreren Kindern.
struct PaneLayout: Identifiable {
    enum Orientation { case sideBySide, stacked }

    let id: UUID
    var pane: Pane?
    var orientation: Orientation = .sideBySide
    var children: [PaneLayout] = []

    static func leaf(_ pane: Pane) -> PaneLayout { PaneLayout(id: pane.id, pane: pane) }

    static func split(_ orientation: Orientation, _ children: [PaneLayout]) -> PaneLayout {
        PaneLayout(id: UUID(), pane: nil, orientation: orientation, children: children)
    }

    var panes: [Pane] {
        if let pane { return [pane] }
        return children.flatMap { $0.panes }
    }

    /// Teilt das Blatt `target`; der neue Bereich kommt davor oder dahinter.
    func splitting(_ target: UUID, orientation: Orientation, newPane: Pane, before: Bool) -> PaneLayout {
        if let pane {
            guard pane.id == target else { return self }
            let fresh = PaneLayout.leaf(newPane)
            return .split(orientation, before ? [fresh, self] : [self, fresh])
        }
        var result = self
        if orientation == self.orientation, let index = children.firstIndex(where: { $0.pane?.id == target }) {
            result.children.insert(PaneLayout.leaf(newPane), at: before ? index : index + 1)
            return result
        }
        result.children = children.map {
            $0.splitting(target, orientation: orientation, newPane: newPane, before: before)
        }
        return result
    }

    /// Entfernt das Blatt `target` und vereinfacht den Baum.
    func removing(_ target: UUID) -> PaneLayout? {
        if let pane { return pane.id == target ? nil : self }
        var result = self
        result.children = children.compactMap { $0.removing(target) }
        if result.children.isEmpty { return nil }
        if result.children.count == 1 { return result.children[0] }
        return result
    }
}
