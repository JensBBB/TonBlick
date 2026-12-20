import SwiftUI

/// Hinweis in einer leeren Liste oder Fläche: Symbol, ein Satz, darunter ein kleiner Text und
/// auf Wunsch ein Knopf. Ersetzt das bloße „Keine Einträge“.
///
///     EmptyState("tray", "Noch keine Videos", "Kanäle hinzufügen, dann erscheinen hier neue Videos.",
///                button: "Kanal hinzufügen") { … }
public struct EmptyState: View {
    let symbol: String
    let title: String
    let text: String?
    let button: String?
    let action: (() -> Void)?
    @Environment(\.textScale) private var ts

    public init(_ symbol: String, _ title: String, _ text: String? = nil,
                button: String? = nil, action: (() -> Void)? = nil) {
        self.symbol = symbol; self.title = title; self.text = text; self.button = button; self.action = action
    }

    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 34 * ts, weight: .light))
                .foregroundStyle(Theme.accent.opacity(0.75))
                .symbolRenderingMode(.hierarchical)
            Text(title).font(.system(size: TS.title3 * ts, weight: .semibold))
            if let text {
                Text(text).font(.system(size: TS.body * ts)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 360)
            }
            if let button, let action {
                Button(button, action: action).buttonStyle(PillButtonStyle()).padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

public extension View {
    /// Zahl springt weich auf den neuen Wert (Ziffern rollen), z. B. bei Watt, Kursen, Score.
    /// `value` ist der angezeigte Wert oder Text. Ohne Bewegung, wenn „Bewegung reduzieren“ an ist.
    func softNumber<V: Equatable>(_ value: V) -> some View { modifier(SoftNumber(value: value)) }
}

private struct SoftNumber<V: Equatable>: ViewModifier {
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(reduceMotion ? nil : .snappy(duration: 0.45), value: value)
    }
}
