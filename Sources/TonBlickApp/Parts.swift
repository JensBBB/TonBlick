import AppKit
import SwiftUI

/// Welche Fenster gerade offen sind. Bewegte Ansichten laufen nur dann: ein geschlossenes SwiftUI-Fenster
/// lebt weiter, und eine `TimelineView` darin würde sonst dauernd weiterzeichnen (kostete 8 %).
@MainActor
final class Visibility: ObservableObject {
    static let shared = Visibility()
    @Published var panel = false
    @Published var settings = false
    @Published var info = false
}

/// Symbole der Programme, aus denen Ton kommt (nach ihrem Namen, wie Core Audio sie liefert)
@MainActor
enum AppIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(_ name: String) -> NSImage? {
        if let i = cache[name] { return i }
        let app = NSWorkspace.shared.runningApplications.first { $0.localizedName == name }
        guard let img = app?.icon else { return nil }
        cache[name] = img
        return img
    }
}

/// Schallplatte mit Rillen, Etikett im Akzent und Tonarm. `angle` dreht Glanz und Etikett;
/// `armDown` legt den Tonarm auf die Platte, sonst ruht er daneben.
struct VinylRecord: View {
    var size: CGFloat
    var angle: Double = 0
    var label: Color = Palette.accent
    var arm = true
    var armDown = false

    var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let r = s * (arm ? 0.40 : 0.5)
            let c = CGPoint(x: arm ? s * 0.42 : s / 2, y: s / 2)
            func circle(_ rad: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)) }
            ctx.fill(circle(r), with: .color(Color(white: 0.1)))
            for k in stride(from: 0.92, to: 0.42, by: -0.09) {
                ctx.stroke(circle(r * k), with: .color(.white.opacity(0.07)), lineWidth: 0.6)
            }
            // Glanz: zwei helle Fächer, die sich mit der Platte drehen
            for base in [angle, angle + .pi] {
                var p = Path()
                p.addArc(center: c, radius: r * 0.95, startAngle: .radians(base - 0.28), endAngle: .radians(base + 0.28), clockwise: false)
                p.addArc(center: c, radius: r * 0.45, startAngle: .radians(base + 0.28), endAngle: .radians(base - 0.28), clockwise: true)
                p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(0.08)))
            }
            ctx.fill(circle(r * 0.34), with: .color(label))
            // Strich auf dem Etikett, damit man das Drehen sieht
            var mark = Path()
            mark.move(to: CGPoint(x: c.x + cos(angle) * r * 0.12, y: c.y + sin(angle) * r * 0.12))
            mark.addLine(to: CGPoint(x: c.x + cos(angle) * r * 0.28, y: c.y + sin(angle) * r * 0.28))
            ctx.stroke(mark, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: max(1, s * 0.015), lineCap: .round))
            ctx.fill(circle(max(1.2, r * 0.04)), with: .color(Color(white: 0.92)))

            guard arm else { return }
            // Tonarm: Drehpunkt oben rechts, Arm mit Knick zum Tonkopf
            let pivot = CGPoint(x: s * 0.9, y: s * 0.14)
            let tip = armDown ? CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.42) : CGPoint(x: s * 0.94, y: s * 0.78)
            let knee = CGPoint(x: armDown ? s * 0.88 : s * 0.95, y: s * 0.55)
            var a = Path()
            a.move(to: pivot); a.addLine(to: knee); a.addLine(to: tip)
            let armColor = Color.secondary
            ctx.stroke(a, with: .color(armColor), style: StrokeStyle(lineWidth: max(1.5, s * 0.025), lineCap: .round, lineJoin: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: pivot.x - s * 0.05, y: pivot.y - s * 0.05, width: s * 0.1, height: s * 0.1)), with: .color(armColor))
            ctx.fill(Path(roundedRect: CGRect(x: tip.x - s * 0.03, y: tip.y - s * 0.045, width: s * 0.06, height: s * 0.09), cornerRadius: s * 0.012),
                     with: .color(armColor))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
