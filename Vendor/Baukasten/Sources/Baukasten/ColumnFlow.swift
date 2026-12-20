import SwiftUI

/// Ordnet Karten in gleich breite Spalten (so viele, wie mit `minWidth` passen), Zeilen oben bündig.
/// Ersatz für `LazyVGrid(.adaptive)`, das unter macOS 27 geänderte Kacheln nicht neu zeichnet.
public struct ColumnFlow: Layout {
    var minWidth: CGFloat
    var maxColumns = Int.max
    var spacing: CGFloat = 12

    public init(minWidth: CGFloat, maxColumns: Int = .max, spacing: CGFloat = 12) {
        self.minWidth = minWidth; self.maxColumns = maxColumns; self.spacing = spacing
    }

    private func columns(_ width: CGFloat, _ n: Int) -> Int {
        // Unendliche/ungültige Breite (z. B. beim Einklappen der Seitenleiste) oder Teiler 0 → kein Int-Absturz
        let fit = (width + spacing) / (minWidth + spacing)
        let possible = fit.isFinite ? Int(max(0, min(fit, CGFloat(Int.max / 2)))) : n
        return max(1, min(n, maxColumns, possible))
    }

    private func rows(_ width: CGFloat, _ subviews: Subviews) -> (cols: Int, colWidth: CGFloat, heights: [CGFloat]) {
        let cols = columns(width, subviews.count)
        let colWidth = (width - spacing * CGFloat(cols - 1)) / CGFloat(cols)
        var heights: [CGFloat] = []
        for start in stride(from: 0, to: subviews.count, by: cols) {
            let row = subviews[start..<min(start + cols, subviews.count)]
            heights.append(row.map { $0.sizeThatFits(ProposedViewSize(width: colWidth, height: nil)).height }.max() ?? 0)
        }
        return (cols, colWidth, heights)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let fallback = minWidth * CGFloat(min(subviews.count, 2))
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? fallback
        let r = rows(width, subviews)
        return CGSize(width: width, height: r.heights.reduce(0, +) + spacing * CGFloat(max(0, r.heights.count - 1)))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard bounds.width.isFinite else { return }
        let r = rows(bounds.width, subviews)
        var y = bounds.minY
        for (i, h) in r.heights.enumerated() {
            for c in 0..<r.cols {
                let idx = i * r.cols + c
                guard idx < subviews.count else { break }
                let x = bounds.minX + CGFloat(c) * (r.colWidth + spacing)
                subviews[idx].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: r.colWidth, height: h))
            }
            y += h + spacing
        }
    }
}
