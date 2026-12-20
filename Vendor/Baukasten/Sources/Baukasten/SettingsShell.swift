import SwiftUI

// Rahmen für das Einstellungsfenster (StyleGuide „Einstellungsfenster“), Vorlage: VideoRadar 2.0

/// Ein Bereich der Einstellungen mit Name, SF Symbol und Kachelfarbe (Schmuck: kein Grün, Orange oder Rot).
public protocol SettingsArea: CaseIterable, Identifiable, Hashable where AllCases: RandomAccessCollection {
    var title: String { get }
    var icon: String { get }
    var color: Color { get }
}

extension SettingsArea {
    public var id: Self { self }
}

/// Bereiche links, daneben die gewählte Seite (meist ein `Form` mit `.formStyle(.grouped)`).
public struct SettingsShell<Pane: SettingsArea, Content: View>: View {
    @Binding var selection: Pane
    /// Größe bei 100 %; Apps mit vielen Eingabefeldern geben mehr vor
    var width: CGFloat = 760
    var height: CGFloat = 480
    /// Schriftgröße der App (1 = 100 %). Das Fenster wächst mit, höchstens bis 1000 × 660.
    var scale: CGFloat = 1
    @ViewBuilder let content: (Pane) -> Content

    public init(selection: Binding<Pane>, width: CGFloat = 760, height: CGFloat = 480, scale: CGFloat = 1,
                @ViewBuilder content: @escaping (Pane) -> Content) {
        _selection = selection
        self.width = width; self.height = height; self.scale = scale
        self.content = content
    }

    public var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 2) {
                ForEach(Pane.allCases) { pane in row(pane) }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(width: 170 * scale)
            Divider()
            content(selection)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: min(width * scale, max(width, 1000)), height: min(height * scale, max(height, 660)))
        .tint(Theme.accent)
        .modifier(SettingsButtons())
    }

    /// Eigene Auswahl statt `List(selection:)`: die von macOS ist ohne Asset-Katalog immer blau
    private func row(_ pane: Pane) -> some View {
        let selected = selection == pane
        return Button { selection = pane } label: {
            HStack(spacing: 8) {
                Image(systemName: pane.icon)
                    .font(.system(size: 10 * scale, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 20 * scale, height: 20 * scale)
                    .background(RoundedRectangle(cornerRadius: 6).fill(pane.color.gradient))
                Text(pane.title).font(.system(size: 13 * scale)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3).padding(.horizontal, 6)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Theme.accent.opacity(0.22) : .clear))
            .animation(.easeOut(duration: 0.15), value: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Kapsel-Knöpfe in den Einstellungen, wenn die App sie nutzt (`Theme.settingsPill`)
private struct SettingsButtons: ViewModifier {
    func body(content: Content) -> some View {
        if Theme.settingsPill { content.buttonStyle(.pill) } else { content }
    }
}
