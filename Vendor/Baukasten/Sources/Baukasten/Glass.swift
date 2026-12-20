import SwiftUI

// Neue Optik (Probe in VideoRadar 2.1, 16.12.2026): Glas, halbdurchsichtige Karten, Farbschein im Hintergrund.

private struct CardGlowKey: EnvironmentKey { static let defaultValue: Color? = nil }

extension EnvironmentValues {
    /// Ist eine Farbe gesetzt, zeichnet `Card` sich halbdurchsichtig mit leichtem Schimmer in dieser Farbe
    public var cardGlow: Color? {
        get { self[CardGlowKey.self] }
        set { self[CardGlowKey.self] = newValue }
    }
}

extension View {
    /// Liquid Glass ab macOS 26, sonst eine Karte in `controlBackgroundColor`.
    /// Systemglas folgt ab macOS 27 dem Glas-Regler in den Systemeinstellungen von selbst.
    /// `interactive` nur für anklickbare Flächen: Das Glas gibt dann beim Klicken nach wie ein Systemknopf.
    @ViewBuilder public func glassCard(cornerRadius: CGFloat = 16, tint: Color? = nil,
                                       interactive: Bool = false) -> some View {
        if #available(macOS 26, *) {
            self.glassEffect(.regular.tint(tint?.opacity(0.12)).interactive(interactive),
                             in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(RoundedRectangle(cornerRadius: cornerRadius).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(Color.primary.opacity(0.08)))
        }
    }

    /// Kapsel aus Glas ab macOS 26, sonst graue Füllung. `interactive` für Umschalter und Knopfgruppen,
    /// nicht für reine Anzeigen (Überschriften) und nicht in jeder Zeile langer Listen (Rechenzeit).
    @ViewBuilder public func glassCapsule(interactive: Bool = false) -> some View {
        if #available(macOS 26, *) {
            self.glassEffect(.regular.interactive(interactive), in: Capsule())
        } else {
            self.background(Capsule().fill(Color.secondary.opacity(0.14)))
        }
    }

    /// Halbdurchsichtige Kartenfläche mit Schimmer und Rand in `glow`, damit der Hintergrund durchscheint
    public func glowSurface(_ glow: Color, cornerRadius: CGFloat = 12, strength: Double = 1) -> some View {
        self
            .background(LinearGradient(colors: [glow.opacity(0.16 * strength), glow.opacity(0.03)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(glow.opacity(0.22 * strength)))
            .shadow(color: glow.opacity(0.12 * strength), radius: 8, y: 3)
    }
}

/// Weicher Farbschein hinter dem Inhalt eines Fensters. Steht bewusst still: eine laufende Animation mit
/// so großem Weichzeichner ließ jede App dauerhaft 5–25 % Rechenzeit verbrauchen und Klicks träge wirken.
/// `intensity` 0…1 steuert die Stärke (z. B. nach aktuellem Verbrauch); Änderungen blenden weich über.
public struct AmbientGlow: View {
    let color: Color
    let intensity: Double

    public init(color: Color, intensity: Double = 0.5) {
        self.color = color
        self.intensity = max(0, min(1, intensity))
    }

    public var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                Circle().fill(color.opacity(0.25 + 0.45 * intensity))
                    .frame(width: w * 0.8, height: w * 0.8)
                    .position(x: w * 0.25, y: h * 0.15)
                Circle().fill(color.opacity(0.12 + 0.30 * intensity))
                    .frame(width: w * 0.6, height: w * 0.6)
                    .position(x: w * 0.85, y: h * 0.75)
                    .hueRotation(.degrees(-18))
            }
            .blur(radius: 110)
            .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.35))
            // Einmal als Bild berechnen, statt bei jedem Neuzeichnen des Inhalts
            .drawingGroup()
        }
        .animation(.easeInOut(duration: 1.2), value: intensity)
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
