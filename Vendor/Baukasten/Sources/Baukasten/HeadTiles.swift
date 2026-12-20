import SwiftUI

/// Eine Kennzahl im Kennzahlen-Kopf: Beschriftung klein in Großbuchstaben, Wert groß, Zusatz darunter.
/// Vorlage DepotBlick (Positionen, Sparpläne, Auswertung, Hochrechnung, Einstellungen).
public struct HeadTile: View {
    let label: String
    let value: String
    var color: Color
    var sub: String?

    public init(label: String, value: String, color: Color = .primary, sub: String? = nil) {
        self.label = label; self.value = value; self.color = color; self.sub = sub
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).sf(TS.caption).foregroundStyle(.secondary).textCase(.uppercase)
            Text(value).sf(22, .semibold).foregroundStyle(color)
            Text(sub ?? " ").sf(TS.caption).foregroundStyle(.secondary)
        }
        .monospacedDigit().lineLimit(1).fixedSize()
    }
}

/// Kacheln nebeneinander; passt die Zeile nicht (schmales Fenster, große Schrift), rutschen sie in die nächste.
public struct TileWrap: Layout {
    var hSpacing: CGFloat
    var vSpacing: CGFloat

    public init(hSpacing: CGFloat = 28, vSpacing: CGFloat = 10) {
        self.hSpacing = hSpacing; self.vSpacing = vSpacing
    }

    private func lines(_ width: CGFloat, _ subviews: Subviews) -> [[(Int, CGSize)]] {
        var out: [[(Int, CGSize)]] = [[]], x: CGFloat = 0
        for (i, v) in subviews.enumerated() {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width { out.append([]); x = 0 }
            out[out.count - 1].append((i, s)); x += s.width + hSpacing
        }
        return out
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 10_000
        let ls = lines(w, subviews)
        let h = ls.reduce(0) { $0 + ($1.map(\.1.height).max() ?? 0) } + vSpacing * CGFloat(max(0, ls.count - 1))
        let used = ls.map { l in l.reduce(0) { $0 + $1.1.width } + hSpacing * CGFloat(max(0, l.count - 1)) }.max() ?? 0
        return CGSize(width: min(w, used), height: h)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for l in lines(bounds.width, subviews) {
            var x = bounds.minX
            for (i, s) in l {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
                x += s.width + hSpacing
            }
            y += (l.map(\.1.height).max() ?? 0) + vSpacing
        }
    }
}

/// Kennzahlen-Kopf über einem Bereich: `HeadTile`s auf getönter Glasfläche, umbrechend.
public struct HeadBar<Content: View>: View {
    var tint: Color?
    let content: Content

    public init(tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.tint = tint; self.content = content()
    }

    public var body: some View {
        TileWrap { content }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 12, tint: tint ?? Theme.accent)
    }
}
