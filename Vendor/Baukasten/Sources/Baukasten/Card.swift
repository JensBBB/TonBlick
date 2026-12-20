import SwiftUI

private struct CardFillKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Karten füllen die ganze Höhe (z. B. nebeneinander in einer Zeile gleich hoch)
    public var cardFill: Bool {
        get { self[CardFillKey.self] }
        set { self[CardFillKey.self] = newValue }
    }
}

/// Kachel mit Überschrift für Übersichten und Auswertungen (StyleGuide „Abstände und Formen“).
/// Ohne Titel und ohne `trailing` entfällt die Kopfzeile.
public struct Card<Content: View>: View {
    let title: String?
    let trailing: AnyView?
    let content: () -> Content
    @Environment(\.cardFill) private var fill
    @Environment(\.cardGlow) private var glow
    @Environment(\.textScale) private var ts

    public init(title: String? = nil, trailing: AnyView? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.trailing = trailing
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if (title?.isEmpty == false) || trailing != nil {
                HStack {
                    Text(title ?? "").font(.system(size: TS.headline * ts, weight: .semibold))
                    Spacer()
                    if let trailing { trailing }
                }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil, alignment: .topLeading)
        .modifier(CardSurface(glow: glow))
    }
}

/// Fläche der Karte: klassisch oder (mit `cardGlow`) halbdurchsichtig mit Schimmer
struct CardSurface: ViewModifier {
    let glow: Color?
    func body(content: Content) -> some View {
        if let glow {
            content.glowSurface(glow)
        } else {
            content
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08)))
        }
    }
}

/// Grüner oder grauer Punkt für an/aus oder erreichbar
public struct StatusDot: View {
    let on: Bool
    public init(on: Bool) { self.on = on }
    public var body: some View {
        Circle().fill(on ? Color.green : Color.secondary.opacity(0.4))
            .frame(width: 8, height: 8)
            .accessibilityLabel(on ? "an" : "aus")
    }
}
