import AppKit

/// Zeichnet die Symbole für die Menüleiste als Vorlage (macOS färbt sie passend zu hell/dunkel).
/// Schallplatte und Schallwelle gibt es nicht als SF Symbol, darum selbst gezeichnet (wie in AudioGrabber).
extension MenuSymbol {
    /// Breite des Symbols in Punkten bei 17 Punkten Höhe
    var width: CGFloat { self == .meter || self == .stereo ? 24 : 17 }
    /// Braucht den echten Pegel (Tap auf den Systemton)
    var usesMeter: Bool { self == .meter || self == .stereo }
}

enum MenuIcons {
    /// Fertig gerasterte Bilder für die Menüleiste. Ein Bild mit Zeichen-Block würde macOS bei jedem Wechsel
    /// mehrmals neu zeichnen (Layout, Aufnahme fürs Menüleisten-Glas); fertige Bitmaps sind billiger.
    @MainActor private static var cache: [String: NSImage] = [:]
    static let frames = 24

    /// Bild Nummer `frame` (0..<frames) der Bewegung; eine Runde ist eine halbe Plattendrehung.
    /// Mit `background` liegt das Symbol farbig in einer dunklen Kapsel (wie die Live-Aktivität von macOS),
    /// sonst als Vorlage, die macOS passend zu hell/dunkel färbt.
    @MainActor static func frame(_ symbol: MenuSymbol, _ frame: Int, playing: Bool, still: Bool, background: Bool, tint: NSColor? = nil,
                                 cover: NSImage? = nil, levels: [Double]? = nil, title: String? = nil, scroll: CGFloat = 0,
                                 paused: Bool = false) -> NSImage {
        let cover = background ? cover : nil
        let paused = background && paused && !playing
        let title = background ? title : nil
        // Pegel und Laufschrift ändern sich laufend: diese Bilder nicht aufheben
        let cacheable = levels == nil && title == nil
        let f = playing && !still ? frame % frames : 0
        let tintKey = tint.map { String(format: "%.2f%.2f%.2f", $0.redComponent, $0.greenComponent, $0.blueComponent) } ?? "-"
        let coverKey = cover.map { "\(ObjectIdentifier($0).hashValue)" } ?? "-"
        let key = "\(symbol.rawValue)-\(f)-\(playing)-\(still)-\(background)-\(tintKey)-\(coverKey)-\(paused)"
        // Nur die Bilder der aktuellen Farbe behalten, sonst wächst der Vorrat mit jedem Cover
        if cache.count > 200 { cache.removeAll() }
        if cacheable, let img = cache[key] { return img }
        let phase = Double(f) / Double(frames) * 2   // Schallplatte: 24 Bilder = eine volle Drehung des Glanzes
        // Mit Cover links ein kleines Bild, rechts daneben das Symbol
        // Rand 12, Cover 15, Abstand 8, Symbol 17, Rand 12: das Cover liegt ganz innerhalb der Rundung
        // Mit Titel: dahinter Abstand 8 und ein Textfeld fester Breite, in dem langer Text durchläuft
        // Der echte Pegel ist breiter (24 statt 17), damit seine neun Balken nicht zu dünn werden
        let symW = symbol.width
        var size = background ? NSSize(width: (cover == nil ? 48 : 64) + symW - 17, height: 24) : NSSize(width: symW, height: 17)
        // Links ausgerichtet: Rand 12 + Symbol 17 + 8 + Titel + Rand 12 (ohne Cover)
        if title != nil { size.width = (cover == nil ? 12 : 12 + 15 + 8) + symW + 8 + titleWidth + 12 }
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        if background {
            NSColor(white: 0.08, alpha: 0.78).setFill()
            // Ecken nicht ganz rund (Wunsch des Nutzers), Radius 7 statt halber Höhe
            NSBezierPath(roundedRect: NSRect(origin: .zero, size: size), xRadius: 7, yRadius: 7).fill()
            let inner: CGFloat = 17
            let sym = image(symbol, phase: phase, playing: playing, still: still, size: inner, levels: levels)
            // Angehalten: blasser, und statt des Symbols ein Pause-Zeichen
            let color = playing ? (tint ?? NSColor(red: 0.66, green: 0.73, blue: 0.32, alpha: 1))
                                : NSColor(white: 1, alpha: paused ? 0.55 : 0.8)
            // Stereo-Pegel beim Abspielen in seinen eigenen Farben (grün, gelb, rot), sonst einfarbig
            let colored = symbol == .stereo && playing && !paused
            let tinted = NSImage(size: sym.size, flipped: false) { r in
                if paused { drawPause(in: r) } else { sym.draw(in: r) }
                if colored {
                    let g = NSGradient(colorsAndLocations: (.systemGreen, 0), (.systemGreen, 0.6), (.systemYellow, 0.8), (.systemRed, 1))!
                    NSGraphicsContext.current?.compositingOperation = .sourceAtop
                    g.draw(in: r, angle: 0)
                    NSGraphicsContext.current?.compositingOperation = .sourceOver
                } else {
                    color.set()
                    r.fill(using: .sourceAtop)
                }
                return true
            }
            // Mit Titel alles links ausrichten (Rand 12), sonst das Symbol mittig
            var symX = title == nil ? (size.width - symW) / 2 : 12
            if let cover {
                let r = NSRect(x: 12, y: (size.height - 15) / 2, width: 15, height: 15)
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(roundedRect: r, xRadius: 3.5, yRadius: 3.5).addClip()
                // Seitenverhältnis halten, mittig beschneiden (Videobilder sind breit)
                let cs = cover.size, side = min(cs.width, cs.height)
                cover.draw(in: r, from: NSRect(x: (cs.width - side) / 2, y: (cs.height - side) / 2, width: side, height: side),
                           operation: .sourceOver, fraction: playing ? 1 : (paused ? 0.45 : 0.6))
                NSGraphicsContext.restoreGraphicsState()
                symX = r.maxX + 8
            }
            // Auf ganze Bildpunkte gelegt (Retina: halbe Punkte), damit nichts verschwimmt
            tinted.draw(in: NSRect(x: (symX * 2).rounded() / 2, y: ((size.height - inner) / 2 * 2).rounded() / 2, width: symW, height: inner))
            if let title {
                let box = NSRect(x: symX + symW + 8, y: 0, width: titleWidth, height: size.height)
                drawTitle(title, in: box, scroll: scroll, playing: playing, paused: paused)
            }
        } else {
            image(symbol, phase: phase, playing: playing, still: still, levels: levels).draw(in: NSRect(origin: .zero, size: size))
        }
        NSGraphicsContext.restoreGraphicsState()
        let img = NSImage(size: size)
        img.addRepresentation(rep)
        img.isTemplate = !background
        img.accessibilityDescription = playing ? "\(appName): Ton läuft" : appName
        if cacheable { cache[key] = img }
        return img
    }

    // MARK: Laufschrift

    static let titleWidth: CGFloat = 130
    /// Abstand zwischen Ende und neuem Anfang der Laufschrift
    static let titleGap = "     •     "

    static func titleAttributes(playing: Bool, paused: Bool = false) -> [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor(white: 1, alpha: playing ? 0.92 : (paused ? 0.5 : 0.6))]
    }

    /// Zwei runde Balken als Pause-Zeichen, mittig im Symbolfeld
    private static func drawPause(in r: NSRect) {
        NSColor.black.setFill()
        let h = r.height * 0.56, w = r.height * 0.17, gap = r.height * 0.16
        let x = r.midX - w - gap / 2, y = r.midY - h / 2
        for bx in [x, x + w + gap] {
            NSBezierPath(roundedRect: NSRect(x: bx, y: y, width: w, height: h), xRadius: w / 2, yRadius: w / 2).fill()
        }
    }

    /// Breite des Titels in Punkten (passt er ins Feld, läuft nichts)
    static func titleLength(_ title: String) -> CGFloat {
        (title as NSString).size(withAttributes: titleAttributes(playing: true)).width
    }

    private static func drawTitle(_ title: String, in box: NSRect, scroll: CGFloat, playing: Bool, paused: Bool) {
        let attrs = titleAttributes(playing: playing, paused: paused)
        let len = titleLength(title)
        // Eigene Ebene: die weichen Kanten radieren nur den Text aus, nicht die Kapsel darunter
        let layer = NSImage(size: box.size, flipped: false) { r in
            // Auf die Versalhöhe mittig gesetzt (wirkt neben Symbol und Cover gerade), auf halbe Punkte gerundet
            let font = NSFont.systemFont(ofSize: 12, weight: .medium)
            let baseline = ((r.height - font.capHeight) / 2 * 2).rounded() / 2
            let y = baseline + font.descender
            if len <= r.width {
                (title as NSString).draw(at: NSPoint(x: 0, y: y), withAttributes: attrs)
            } else {
                // Text, Lücke, Text: so läuft der Anfang nahtlos wieder herein
                ((title + titleGap + title) as NSString).draw(at: NSPoint(x: -scroll, y: y), withAttributes: attrs)
                if let ctx = NSGraphicsContext.current {
                    // Weich ausgeblendet: rechts immer, links erst, sobald der Text losläuft
                    let fade: CGFloat = 14
                    let left = min(fade, scroll)
                    ctx.compositingOperation = .destinationOut
                    if left > 0 {
                        NSGradient(colors: [.black, .clear])?.draw(in: NSRect(x: 0, y: 0, width: left, height: r.height), angle: 0)
                    }
                    NSGradient(colors: [.clear, .black])?.draw(in: NSRect(x: r.width - fade, y: 0, width: fade, height: r.height), angle: 0)
                    ctx.compositingOperation = .sourceOver
                }
            }
            return true
        }
        layer.draw(in: box)
    }

    @MainActor static func image(_ symbol: MenuSymbol, phase: Double, playing: Bool, still: Bool = false, size: CGFloat = 17,
                                 levels: [Double]? = nil) -> NSImage {
        // Höhe `size`, Breite nach dem Symbol (Pegel 24 zu 17)
        let img = NSImage(size: NSSize(width: size * symbol.width / 17, height: size), flipped: false) { r in
            guard let ctx = NSGraphicsContext.current else { return true }
            // In Einheiten von 17 Höhe zeichnen, auf die gewünschte Größe gestreckt
            let t = NSAffineTransform(); t.scale(by: r.height / 17); t.concat()
            switch symbol {
            case .record: drawRecord(ctx, angle: -phase * .pi, shine: playing)
            case .wave: drawWave(heights: waveHeights(phase: phase, playing: playing, still: still))
            case .meter:
                // Echte Höhen vom Pegel; ohne (Vorschau, Freigabe fehlt) wie die Welle
                if let levels, playing { drawWave(heights: levels.map { 0.12 + 0.88 * $0 }, width: symbol.width) }
                else { drawWave(heights: meterHeights(phase: phase, playing: playing, still: still), width: symbol.width) }
            case .stereo:
                // levels = [links, rechts, Spitze links, Spitze rechts]; ohne echte Werte nach Gefühl
                let v = levels.flatMap { $0.count == 4 && playing ? $0 : nil } ?? stereoGuess(phase: phase, playing: playing, still: still)
                drawStereo(v, width: symbol.width)
            }
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = playing ? "\(appName): Ton läuft" : appName
        return img
    }

    /// Platte mit Rillen, Etikett und Loch; beim Abspielen wandert ein ausgesparter Glanz mit dem Winkel
    private static func drawRecord(_ ctx: NSGraphicsContext, angle: Double, shine: Bool) {
        let c = NSPoint(x: 8.5, y: 8.5)
        func ring(_ radius: CGFloat) -> NSBezierPath {
            NSBezierPath(ovalIn: NSRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
        }
        NSColor.black.setFill()
        ring(8).fill()
        ctx.compositingOperation = .destinationOut
        NSColor.black.setStroke()
        for radius in [6.6, 5.2] as [CGFloat] {
            let p = ring(radius); p.lineWidth = 0.6; p.stroke()
        }
        if shine {
            let deg = CGFloat(angle * 180 / .pi)
            let p = NSBezierPath()
            p.appendArc(withCenter: c, radius: 7.1, startAngle: deg - 22, endAngle: deg + 22)
            p.appendArc(withCenter: c, radius: 4.3, startAngle: deg + 22, endAngle: deg - 22, clockwise: true)
            p.close(); p.fill()
        }
        let gap = ring(3.4); gap.lineWidth = 0.9; gap.stroke()
        ring(0.9).fill()
        ctx.compositingOperation = .sourceOver
    }

    /// Balken wie ein Pegel; Höhen 0…1. Fünf breite (Welle, 17 Einheiten) oder neun (echter Pegel, 24 Einheiten)
    private static func drawWave(heights: [Double], width: CGFloat = 17) {
        NSColor.black.setFill()
        let many = heights.count > 5
        let w: CGFloat = many ? 1.7 : 2.2, gap: CGFloat = many ? 1.0 : 1.3
        let total = CGFloat(heights.count) * w + CGFloat(heights.count - 1) * gap
        var x = (width - total) / 2
        for h in heights {
            let bar = max(2.2, CGFloat(h) * 15)
            NSBezierPath(roundedRect: NSRect(x: x, y: (17 - bar) / 2, width: w, height: bar), xRadius: w / 2, yRadius: w / 2).fill()
            x += w + gap
        }
    }

    /// Zwei waagerechte Balken übereinander (oben links, unten rechts) mit Spitzenmarke
    private static func drawStereo(_ v: [Double], width: CGFloat) {
        NSColor.black.setFill()
        let h: CGFloat = 4.6, x0: CGFloat = 1, full = width - 2
        for (k, y) in [CGFloat(9.6), 2.8].enumerated() {
            // Leerer Balken als feine Linie, damit die Form auch bei Stille erkennbar bleibt
            NSColor.black.withAlphaComponent(0.28).setFill()
            NSBezierPath(roundedRect: NSRect(x: x0, y: y, width: full, height: h), xRadius: h / 2, yRadius: h / 2).fill()
            NSColor.black.setFill()
            let w = max(h, full * CGFloat(min(1, max(0, v[k]))))
            NSBezierPath(roundedRect: NSRect(x: x0, y: y, width: w, height: h), xRadius: h / 2, yRadius: h / 2).fill()
            let p = CGFloat(min(1, max(0, v[k + 2])))
            if p > 0.05 { NSBezierPath(rect: NSRect(x: x0 + max(0, full * p - 1.4), y: y - 0.6, width: 1.4, height: h + 1.2)).fill() }
        }
    }

    private static func stereoGuess(phase: Double, playing: Bool, still: Bool) -> [Double] {
        guard playing else { return [0.25, 0.2, 0, 0] }
        if still { return [0.7, 0.65, 0.8, 0.75] }
        let l = 0.35 + 0.5 * abs(sin(phase * 2 * .pi)), r = 0.35 + 0.5 * abs(sin(phase * 3 * .pi / 2 + 0.7))
        return [l, r, min(1, l + 0.1), min(1, r + 0.1)]
    }

    /// Neun Balken nach Gefühl (Vorschau, oder wenn die Freigabe fehlt)
    private static func meterHeights(phase: Double, playing: Bool, still: Bool) -> [Double] {
        let n = LevelMeter.bandCount
        guard playing else { return (0..<n).map { 0.2 + 0.25 * sin(Double($0) / Double(n - 1) * .pi) } }
        if still { return (0..<n).map { 0.5 + 0.5 * sin(Double($0) / Double(n - 1) * .pi) } }
        return (0..<n).map { i in 0.2 + 0.8 * abs(sin(phase * Double(2 + i % 4) * .pi / 2 + Double(i) * 0.9)) }
    }

    private static func waveHeights(phase: Double, playing: Bool, still: Bool) -> [Double] {
        guard playing else { return [0.25, 0.45, 0.65, 0.45, 0.25] }
        if still { return [0.55, 0.85, 1, 0.85, 0.55] }
        // Ganzzahlige Vielfache von π, damit die Bewegung nach einer Runde (phase 0…2) nahtlos weiterläuft
        let speeds = [2.0, 3.0, 5.0, 4.0, 2.0].map { $0 * .pi / 2 }, offsets = [0.0, 1.1, 2.3, 0.6, 3.1]
        return (0..<5).map { i in 0.25 + 0.75 * abs(sin(phase * speeds[i] + offsets[i])) }
    }
}
