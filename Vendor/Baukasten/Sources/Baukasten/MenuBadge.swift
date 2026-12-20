import AppKit

/// Farbige Plakette für die Menüleiste: abgerundete Fläche in einer Farbe, weißes Symbol, daneben eine Zahl.
/// Vorlage MacBlick (Score-Balken); genutzt in StromBlick, OrdnerSync, VideoRadar und DepotBlick.
/// Als fertiges Bild (keine Vorlage), damit die Farbe bleibt: `Image(nsImage: MenuBadge.image(…))`.
public enum MenuBadge {
    /// Höhe passend zur Menüleiste
    public static let height: CGFloat = 20

    /// `symbol`: SF Symbol; `text`: Zahl oder kurzer Text (nil = nur Symbol); `rotation` in Grad (z. B. drehende Pfeile)
    public static func image(symbol: String, text: String? = nil, color: NSColor, rotation: CGFloat = 0) -> NSImage {
        let attrs = textAttributes
        let textW = text.map { ($0 as NSString).size(withAttributes: attrs).width } ?? 0
        let symW: CGFloat = 14, padL: CGFloat = 5, padR: CGFloat = text == nil ? 5 : 7, gap: CGFloat = text == nil ? 0 : 4
        let size = NSSize(width: (padL + symW + gap + textW + padR).rounded(.up), height: height)
        let image = NSImage(size: size, flipped: false) { rect in
            let shape = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 5, yRadius: 5)
            NSGradient(starting: color.blended(withFraction: 0.18, of: .white) ?? color, ending: color)?.draw(in: shape, angle: -90)
            let cfg = NSImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
            if let sym = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
                let ss = sym.size
                let center = NSPoint(x: padL + symW / 2, y: rect.height / 2)
                NSGraphicsContext.saveGraphicsState()
                shadow.set()
                if rotation != 0 {
                    let t = NSAffineTransform()
                    t.translateX(by: center.x, yBy: center.y)
                    t.rotate(byDegrees: -rotation)
                    t.translateX(by: -center.x, yBy: -center.y)
                    t.concat()
                }
                sym.draw(in: NSRect(x: center.x - ss.width / 2, y: center.y - ss.height / 2, width: ss.width, height: ss.height))
                NSGraphicsContext.restoreGraphicsState()
            }
            if let text {
                let t = text as NSString, ts = t.size(withAttributes: attrs)
                t.draw(at: NSPoint(x: padL + symW + gap, y: (rect.height - ts.height) / 2), withAttributes: attrs)
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Stufenlose Ampelfarbe: 1 = grün, 0,5 = gelb, 0 = rot (wie der Score in MacBlick)
    public static func traffic(_ good: Double) -> NSColor {
        let f = CGFloat(min(max(good, 0), 1))
        return NSColor(hue: f * 0.33, saturation: 0.9, brightness: 0.74 - 0.2 * f, alpha: 1)
    }

    /// Grau für „keine Daten“ oder „nichts Neues“
    public static let idle = NSColor(white: 0.45, alpha: 1)

    private static var shadow: NSShadow {
        let s = NSShadow()
        s.shadowColor = NSColor(white: 0, alpha: 0.55)
        s.shadowBlurRadius = 1.5
        s.shadowOffset = NSSize(width: 0, height: -0.5)
        return s
    }

    private static var textAttributes: [NSAttributedString.Key: Any] {
        [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white, .shadow: shadow]
    }
}
