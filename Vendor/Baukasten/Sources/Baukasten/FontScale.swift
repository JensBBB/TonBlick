import SwiftUI

// StyleGuide „Schriftgröße“: in jeder App einstellbar, ⌘+ / ⌘− / ⌘0, gilt für alle Fenster

/// Eingestellte Schriftgröße, gilt für alle Fenster (UserDefaults „textScale“)
public final class FontScale: ObservableObject {
    public static let shared = FontScale()
    public static let scales: [Double] = [0.85, 1, 1.15, 1.3, 1.5]

    @Published public var value: Double { didSet { UserDefaults.standard.set(value, forKey: "textScale") } }

    private init() { value = UserDefaults.standard.object(forKey: "textScale") as? Double ?? 1 }

    public func bigger() { value = Self.scales.first { $0 > value + 0.001 } ?? value }
    public func smaller() { value = Self.scales.last { $0 < value - 0.001 } ?? value }
}

/// Ohne gesetzten Wert gilt `Theme.scale`
private struct TextScaleKey: EnvironmentKey { static var defaultValue: CGFloat { Theme.scale } }

extension EnvironmentValues {
    /// Faktor für alle Schriften und schriftabhängigen Maße (1 = 100 %)
    public var textScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}

/// Grundgrößen bei 100 % (entsprechen den Textstilen von macOS)
public enum TS {
    public static let caption2: CGFloat = 10
    public static let caption: CGFloat = 11
    public static let callout: CGFloat = 12
    public static let body: CGFloat = 13
    public static let headline: CGFloat = 13
    public static let title3: CGFloat = 15
    public static let title2: CGFloat = 17
}

private struct ScaledFont: ViewModifier {
    @Environment(\.textScale) private var s
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    func body(content: Content) -> some View {
        content.font(.system(size: size * s, weight: weight, design: design))
    }
}

/// Setzt Schriftfaktor und Grundschrift für ein ganzes Fenster
private struct ScaledWindow: ViewModifier {
    @ObservedObject private var fs = FontScale.shared
    func body(content: Content) -> some View {
        content.sf(TS.body).environment(\.textScale, CGFloat(fs.value))
    }
}

extension View {
    /// Systemschrift in der eingestellten Schriftgröße
    public func sf(_ size: CGFloat, _ weight: Font.Weight = .regular, _ design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }

    /// Am Wurzel-View jedes Fensters: eingestellte Schriftgröße anwenden
    public func scaledWindow() -> some View { modifier(ScaledWindow()) }

    /// Tooltip nur setzen, wenn es einen Text gibt – ein leerer Tooltip verdeckt sonst die der Unterelemente
    @ViewBuilder public func helpIfAny(_ text: String) -> some View {
        if text.isEmpty { self } else { help(text) }
    }
}

/// Menüeinträge für ⌘+ / ⌘− / ⌘0 (im Menü „Darstellung“)
public struct FontScaleCommands: View {
    @ObservedObject private var fs = FontScale.shared
    public init() {}
    public var body: some View {
        Button("Schrift größer") { fs.bigger() }.keyboardShortcut("+")
        Button("Schrift kleiner") { fs.smaller() }.keyboardShortcut("-")
        Button("Normale Schriftgröße") { fs.value = 1 }.keyboardShortcut("0")
        Divider()
    }
}

/// Auswahl der Schriftgröße für die Einstellungen › Allgemein
public struct FontScaleSection: View {
    @ObservedObject private var fs = FontScale.shared
    public init() {}
    public var body: some View {
        Section("Schrift") {
            Picker("Schriftgröße", selection: $fs.value) {
                ForEach(FontScale.scales, id: \.self) { v in Text("\(Int((v * 100).rounded())) %").tag(v) }
            }
            Text("Gilt für alle Fenster. Schneller: ⌘+ und ⌘− im Menü „Darstellung“, ⌘0 setzt zurück.")
                .sf(TS.caption).foregroundStyle(.secondary)
        }
    }
}
