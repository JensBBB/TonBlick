import AppKit

/// Liest die kräftigste Farbe aus einem Cover (wie die Live-Aktivität von macOS).
/// Das Bild wird auf 24 × 24 verkleinert; Farbtöne kommen in 12 Fächer, gewichtet nach Sättigung und Helligkeit.
/// Das stärkste Fach gewinnt; die Farbe wird so aufgehellt, dass sie auf der dunklen Kapsel gut lesbar ist.
enum CoverColor {
    static func vibrant(_ image: NSImage) -> NSColor? {
        let n = 24
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
        NSGraphicsContext.restoreGraphicsState()

        var weight = [Double](repeating: 0, count: 12)
        var sum = [(h: Double, s: Double, b: Double)](repeating: (0, 0, 0), count: 12)
        for x in 0..<n {
            for y in 0..<n {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
                guard s > 0.25, b > 0.25 else { continue }   // Grau, Schwarz und Weiß zählen nicht
                let bin = min(11, Int(h * 12))
                let w = Double(s * b)
                weight[bin] += w
                sum[bin].h += Double(h) * w; sum[bin].s += Double(s) * w; sum[bin].b += Double(b) * w
            }
        }
        guard let best = weight.indices.max(by: { weight[$0] < weight[$1] }), weight[best] > 4 else { return nil }
        let w = weight[best]
        let s = min(0.85, max(0.45, sum[best].s / w))
        let b = max(0.85, sum[best].b / w)
        return NSColor(hue: sum[best].h / w, saturation: s, brightness: b, alpha: 1)
    }
}
