import Foundation

/// Einfache Subsequenz-Suche mit Bonus für Treffer am Wortanfang und am Dateinamen.
enum FuzzyMatch {
    static func score(query: String, in candidate: String) -> Int? {
        guard !query.isEmpty else { return 0 }
        let q = Array(query.lowercased())
        let c = Array(candidate.lowercased())
        let nameStart = (candidate.lastIndex(of: "/").map { candidate.distance(from: candidate.startIndex, to: $0) + 1 }) ?? 0

        var qi = 0, score = 0, previous = -2
        for (ci, ch) in c.enumerated() where qi < q.count && ch == q[qi] {
            score += 1
            if ci == previous + 1 { score += 3 }                     // zusammenhängend
            if ci == 0 || "/._- ".contains(c[ci - 1]) { score += 4 } // Wortanfang
            if ci >= nameStart { score += 2 }                        // im Dateinamen
            previous = ci
            qi += 1
        }
        return qi == q.count ? score - c.count / 20 : nil
    }
}
