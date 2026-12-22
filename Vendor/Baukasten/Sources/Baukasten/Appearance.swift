import AppKit
import SwiftUI

/// Hell, Dunkel oder wie das System; gilt für die ganze App und bleibt gespeichert
public enum AppearanceMode: String, CaseIterable, Sendable {
    case system, light, dark

    public var name: String {
        switch self {
        case .system: "Wie System"
        case .light: "Hell"
        case .dark: "Dunkel"
        }
    }

    public var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    var tile: Color {
        switch self {
        case .system: .gray
        case .light: Color(red: 0.96, green: 0.66, blue: 0.16)
        case .dark: Color(red: 0.22, green: 0.33, blue: 0.52)
        }
    }

    public var next: AppearanceMode {
        switch self {
        case .system: .light
        case .light: .dark
        case .dark: .system
        }
    }
}

/// Gespeicherte Darstellung („appearanceMode“ in den UserDefaults der App)
@MainActor
public final class AppearanceStore: ObservableObject {
    public static let shared = AppearanceStore()

    @Published public var mode: AppearanceMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "appearanceMode")
            apply()
        }
    }

    private init() {
        mode = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearanceMode") ?? "") ?? .system
    }

    /// Setzt die Darstellung für alle Fenster; beim Start einmal aufrufen
    public func apply() {
        let a: NSAppearance? = switch mode {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        let app = NSApplication.shared
        if app.appearance != a { app.appearance = a }
    }

    /// Beim Start aufrufen (vor dem ersten Fenster), z. B. in `App.init`
    public static func applySaved() { shared.apply() }
}

/// Knopf mit Sonne/Mond: wechselt reihum Wie System → Hell → Dunkel
public struct AppearanceButton: View {
    @ObservedObject private var store = AppearanceStore.shared
    @ViewState private var hover = false
    @Environment(\.textScale) private var ts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.3)) { store.mode = store.mode.next }
        } label: {
            Image(systemName: store.mode.symbol)
                .font(.system(size: 10 * ts, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .rotationEffect(.degrees(hover && !reduceMotion ? 20 : 0))
                .frame(width: 20 * ts, height: 20 * ts)
                .background(RoundedRectangle(cornerRadius: 6).fill(store.mode.tile.gradient))
                .frame(width: max(32, 28 * ts), height: max(32, 28 * ts))
                .background(RoundedRectangle(cornerRadius: 7).fill(hover ? Color.primary.opacity(0.07) : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.spring(duration: 0.4, bounce: 0.4)) { hover = h } }
        .help("Darstellung: \(store.mode.name) – klicken für \(store.mode.next.name)")
        .accessibilityLabel("Darstellung: \(store.mode.name)")
        .onAppear { store.apply() }
    }
}

/// Menüpunkt „Darstellung“ mit Untermenü (für Menüleisten-Apps)
@MainActor
public final class AppearanceMenu: NSObject, NSMenuDelegate {
    public static let shared = AppearanceMenu()

    public func item() -> NSMenuItem {
        let item = NSMenuItem(title: "Darstellung", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for (i, m) in AppearanceMode.allCases.enumerated() {
            let e = NSMenuItem(title: m.name, action: #selector(pick(_:)), keyEquivalent: "")
            e.target = self
            e.tag = i
            e.state = AppearanceStore.shared.mode == m ? .on : .off
            e.image = NSImage(systemSymbolName: m.symbol, accessibilityDescription: nil)
            sub.addItem(e)
        }
        sub.delegate = self
        item.submenu = sub
        return item
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        for e in menu.items { e.state = AppearanceMode.allCases[e.tag] == AppearanceStore.shared.mode ? .on : .off }
    }

    @objc private func pick(_ sender: NSMenuItem) {
        AppearanceStore.shared.mode = AppearanceMode.allCases[sender.tag]
    }
}
