import AppKit
import SwiftUI

/// Galaxie als Arbeitsanzeige: Sterne in drei Spiralarmen, innen schneller als außen, Kern glüht.
/// `density` 0…1 bestimmt, wie viele Sterne zu sehen sind (z. B. Fortschritt oder gefundene Dateien).
/// Größe legt der Aufrufer per `.frame` fest; Striche und Punkte wachsen mit. Kleines Canvas ohne Weichzeichner,
/// 30 Bilder/s; bei „Bewegung reduzieren“ steht sie still. Vorlage MacBlick (Analyse), genutzt in AudioGrabber.
public struct ActivityGalaxy: View {
    let density: Double
    let colors: [Color]
    private static let maxStars = 420

    /// `colors`: Farben für einzelne helle Sterne (leer = nur Akzent und Weiß)
    public init(density: Double, colors: [Color] = []) {
        self.density = density
        self.colors = colors
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { tl in
            let t = reduceMotion ? 0.8 : tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in draw(ctx, size, t) }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let R = min(size.width, size.height) / 2 - 2
        let s = max(0.45, R / 164)
        let accent = Theme.accent
        func dot(_ p: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)) }
        ctx.fill(dot(c, R), with: .radialGradient(Gradient(colors: [accent.opacity(0.22), accent.opacity(0.06), accent.opacity(0)]),
                                                 center: c, startRadius: 0, endRadius: R))
        // kleine Flächen brauchen weniger Sterne
        let cap = Double(Self.maxStars) * min(1, Double(R) / 160 + 0.15)
        let shown = 30 + (cap - 30) * min(1, max(0, density))
        for i in 0..<Self.maxStars {
            let alpha = min(1, shown - Double(i))
            guard alpha > 0 else { break }
            let rr = 0.05 + 0.92 * sqrt(Self.hash(i, 1))
            let arm = Double(i % 3) * 2 * .pi / 3
            let spread = (Self.hash(i, 2) - 0.5) * (0.25 + 0.6 * (1 - rr))
            let a = arm + rr * 3.4 + spread - t * 0.32 / (0.25 + rr)
            let p = CGPoint(x: c.x + R * rr * cos(a), y: c.y + R * rr * sin(a) * 0.82)
            let twinkle = 0.65 + 0.35 * sin(t * (1.5 + 3 * Self.hash(i, 3)) + Double(i))
            let big = Self.hash(i, 4)
            let r = max(0.45, (0.5 + 1.6 * big * big) * s)
            let col: Color = rr < 0.3 ? .white : (big > 0.8 && !colors.isEmpty ? colors[i % colors.count] : accent)
            if big > 0.85 { ctx.fill(dot(p, r * 3), with: .color(col.opacity(0.12 * alpha * twinkle))) }
            ctx.fill(dot(p, r), with: .color(col.opacity((rr < 0.3 ? 0.9 : 0.75) * alpha * twinkle)))
        }
        let core = max(6, 22 * s)
        ctx.fill(dot(c, core), with: .radialGradient(Gradient(colors: [.white.opacity(0.95), accent.opacity(0.5), accent.opacity(0)]),
                                                    center: c, startRadius: 0, endRadius: core))
    }

    /// feste Zufallszahl 0…1
    static func hash(_ i: Int, _ j: Int) -> Double {
        var x = UInt64(bitPattern: Int64(i &* 73_856_093 ^ j &* 19_349_663)) &+ 0x9E37_79B9_7F4A_7C15
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        x ^= x >> 31
        return Double(x & 0xFFFF) / 65536
    }
}
