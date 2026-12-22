import SwiftUI

/// Kachel-Symbol der Seitenleiste wie in den Systemeinstellungen (weißes Zeichen auf farbigem Grund),
/// wächst mit der Schriftgröße
public struct SidebarIcon: View {
    let symbol: String
    let color: Color
    @Environment(\.textScale) private var ts
    public init(symbol: String, color: Color) { self.symbol = symbol; self.color = color }
    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 10 * ts, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 20 * ts, height: 20 * ts)
            .background(RoundedRectangle(cornerRadius: 6).fill(color.gradient))
    }
}

/// Unten in der Seitenleiste: Einstellungen öffnen (⌘,). Graue Kachel wie die Bereiche darüber;
/// das Zahnrad (nur das Zeichen, nicht die Kachel) dreht sich beim Zeigen ein Stück.
public struct SettingsRow: View {
    @ViewState private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var ts

    public init() {}

    public var body: some View {
        HStack(spacing: 2) {
            settings
            AppearanceButton()
        }
    }

    private var settings: some View {
        SettingsLink {
            HStack(spacing: 8) {
                Image(systemName: "gearshape")
                    .font(.system(size: 10 * ts, weight: .semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(hover && !reduceMotion ? 60 : 0))
                    .frame(width: 20 * ts, height: 20 * ts)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.gradient))
                Text("Einstellungen").font(.system(size: TS.body * ts)).foregroundStyle(.primary).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3).padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(hover ? Color.primary.opacity(0.07) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.spring(duration: 0.4, bounce: 0.4)) { hover = h } }
        .help("Einstellungen öffnen (⌘,)")
    }
}
