import SwiftUI

// StyleGuide „PillButtonStyle“: einheitliche Kapsel-Knöpfe und -Umschalter wie in VideoRadar

/// Kapsel, mindestens 32 pt hoch; `.pillProminent` im Akzent gefüllt für die Hauptaktion,
/// `.pillDestructive` rot hinterlegt für Löschen und andere riskante Schritte.
public struct PillButtonStyle: ButtonStyle {
    public var prominent = false
    public var destructive = false

    public init(prominent: Bool = false, destructive: Bool = false) {
        self.prominent = prominent
        self.destructive = destructive
    }

    public func makeBody(configuration: Configuration) -> some View {
        PillButton(configuration: configuration, prominent: prominent, danger: destructive)
    }

    private struct PillButton: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        let danger: Bool
        @Environment(\.isEnabled) private var enabled
        @ViewState private var hover = false
        @Environment(\.textScale) private var s

        var body: some View {
            let destructive = danger || configuration.role == .destructive
            let active = enabled && (hover || configuration.isPressed)
            configuration.label
                .font(.system(size: 13 * s, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(prominent ? Color.white : destructive ? Theme.bad : Color.primary)
                .padding(.horizontal, 14 * s)
                .frame(minHeight: 32 * s)
                .background(Capsule().fill(prominent ? Theme.accent.opacity(active ? 0.85 : 1)
                                           : danger ? Theme.bad.opacity(active ? 0.2 : 0.11)
                                           : Color.secondary.opacity(active ? 0.22 : 0.14)))
                .overlay(Capsule().stroke(prominent ? Color.clear : Color.primary.opacity(0.08)))
                .contentShape(Capsule())
                .opacity(enabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .onHover { hover = $0 }
                .animation(.easeOut(duration: 0.12), value: hover)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    public static var pill: PillButtonStyle { PillButtonStyle() }
    public static var pillProminent: PillButtonStyle { PillButtonStyle(prominent: true) }
    public static var pillDestructive: PillButtonStyle { PillButtonStyle(destructive: true) }
}

/// Umschalter statt `.segmented`: Kapsel aus klickbarem Glas (vor macOS 26 grau), die gewählte Möglichkeit im Akzent gefüllt.
public struct CapsulePicker<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]
    @Environment(\.isEnabled) private var enabled
    @Environment(\.textScale) private var s

    public init(selection: Binding<T>, options: [(T, String)]) {
        _selection = selection
        self.options = options
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let on = options[i].0 == selection
                Button { selection = options[i].0 } label: {
                    Text(options[i].1)
                        .font(.system(size: 13 * s, weight: .medium))
                        .lineLimit(1).fixedSize()
                        .foregroundStyle(on ? Color.white : Color.secondary)
                        .padding(.horizontal, 12 * s)
                        .frame(minHeight: 28 * s)
                        .background(Capsule().fill(on ? Theme.accent : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .fixedSize()
        .glassCapsule(interactive: true)
        .animation(.snappy(duration: 0.2), value: selection)
        .opacity(enabled ? 1 : 0.5)
    }
}

/// Textknopf im Akzent (statt `.link`, das immer das Blau von macOS nimmt)
public struct AccentLinkStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { LinkBody(configuration: configuration) }

    private struct LinkBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .foregroundStyle(enabled ? Theme.accent : Color.secondary)
                .opacity(configuration.isPressed ? 0.6 : 1)
                .contentShape(Rectangle())
                .onHover { inside in if enabled { (inside ? NSCursor.pointingHand : NSCursor.arrow).set() } }
        }
    }
}

extension ButtonStyle where Self == AccentLinkStyle {
    public static var accentLink: AccentLinkStyle { AccentLinkStyle() }
}
