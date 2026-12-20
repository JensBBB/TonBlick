import SwiftUI

// StyleGuide „Info-Knopf“: oben rechts in der Fensterleiste, in allen Apps gleich

/// Info-Knopf ganz rechts in der Fensterleiste; ohne Aktion öffnet er das Fenster „info“
public struct InfoToolbarItem: ToolbarContent {
    var action: (@MainActor () -> Void)?
    public init(action: (@MainActor () -> Void)? = nil) { self.action = action }
    public var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) { InfoButton(action: action) }
    }
}

private struct InfoButton: View {
    @Environment(\.openWindow) private var openWindow
    let action: (@MainActor () -> Void)?
    var body: some View {
        Button { if let action { action() } else { openWindow(id: "info") } } label: {
            Image(systemName: "info.circle")
        }
        .buttonStyle(InfoButtonStyle())
        .help("Versionen und Änderungen")
        .accessibilityLabel("Versionen und Änderungen")
    }
}

/// Aussehen wie die Knöpfe in OrdnerSync: abgerundetes Rechteck mit Rahmen, feste Größe in allen Apps
private struct InfoButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { InfoButtonBody(configuration: configuration) }

    private struct InfoButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @ViewState private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: 13))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color(nsColor: hover ? .unemphasizedSelectedContentBackgroundColor : .controlBackgroundColor))
                )
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.14)))
                .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
                .opacity(configuration.isPressed ? 0.8 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 7))
                .onHover { hover = $0 }
        }
    }
}
