import AppKit
import SwiftUI

extension View {
    /// Macht eine `Table` nur so hoch wie ihre Zeilen (höchstens so hoch wie der Platz reicht).
    /// So malt macOS die Zeilenstreifen nicht in die leere Fläche unter der letzten Zeile.
    /// `rows` ändert sich mit Filter/Suche und löst die neue Messung aus.
    public func fitTableHeight(rows: Int) -> some View {
        modifier(FitTableHeight(rows: rows))
    }
}

private struct FitTableHeight: ViewModifier {
    let rows: Int
    @ViewState private var height: CGFloat?

    func body(content: Content) -> some View {
        content
            .background(TableHeightReader(rows: rows, height: $height))
            .frame(maxHeight: height ?? .infinity)
            .layoutPriority(1)
    }
}

/// Sucht die NSTableView hinter der SwiftUI-Tabelle und misst die Höhe aller Zeilen samt Kopfzeile
private struct TableHeightReader: NSViewRepresentable {
    let rows: Int
    @Binding var height: CGFloat?

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { measure(view) }
        // Zeilen werden teils erst einen Moment später angelegt
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { measure(view) }
    }

    private func measure(_ view: NSView) {
        guard let root = view.window?.contentView,
              let scroll = Self.scrollView(near: view, in: root),
              let table = scroll.documentView as? NSTableView else { return }
        table.layoutSubtreeIfNeeded()
        let n = table.numberOfRows
        let top = n > 0 ? table.rect(ofRow: 0).minY : 0
        let rowsHeight = n > 0 ? table.rect(ofRow: n - 1).maxY + top : 0
        let insets = scroll.contentView.contentInsets
        let chrome = insets.top + insets.bottom + (scroll.frame.height - scroll.contentView.frame.height)
        let header = insets.top == 0 ? (table.headerView?.frame.height ?? 0) : 0
        let h = ceil(rowsHeight + chrome + header + 2)
        if height == nil || abs((height ?? 0) - h) > 0.5 { height = h }
    }

    /// Die Tabelle, deren Rahmen mit dem des Hintergrund-Views übereinstimmt
    private static func scrollView(near view: NSView, in root: NSView) -> NSScrollView? {
        let target = view.convert(view.bounds, to: nil)
        var best: NSScrollView?
        var bestDist = CGFloat.infinity
        func walk(_ v: NSView) {
            if let s = v as? NSScrollView, s.documentView is NSTableView {
                let f = s.convert(s.bounds, to: nil)
                let d = abs(f.minX - target.minX) + abs(f.maxY - target.maxY) + abs(f.width - target.width)
                if d < bestDist { bestDist = d; best = s }
            }
            v.subviews.forEach(walk)
        }
        walk(root)
        return bestDist < 40 ? best : nil
    }
}
