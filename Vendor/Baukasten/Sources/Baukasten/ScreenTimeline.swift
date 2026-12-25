import AppKit
import SwiftUI

/// `TimelineView` für bewegte Bilder, die anhält, solange ihr Fenster nicht zu sehen ist (geschlossen, verdeckt,
/// im Dock oder auf einem anderen Schreibtisch). Eine gewöhnliche `TimelineView` zeichnet dort weiter und
/// kostet dauernd Rechenzeit. Aufruf wie `TimelineView(.animation(minimumInterval:paused:))`.
public struct ScreenTimeline<Content: View>: View {
    private let interval: Double?
    private let paused: Bool
    private let content: (TimelineViewDefaultContext) -> Content
    @ViewState private var onScreen = true

    public init(minimumInterval: Double? = nil, paused: Bool = false,
                @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) {
        interval = minimumInterval
        self.paused = paused
        self.content = content
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: interval, paused: paused || !onScreen)) { content($0) }
            .background(WindowWatcher { if onScreen != $0 { onScreen = $0 } }.accessibilityHidden(true))
    }
}

/// Meldet, ob das Fenster dieser Ansicht gerade zu sehen ist
private struct WindowWatcher: NSViewRepresentable {
    let changed: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> Probe { let v = Probe(); v.changed = changed; return v }
    func updateNSView(_ v: Probe, context: Context) { v.changed = changed }

    final class Probe: NSView {
        var changed: (@MainActor (Bool) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let name = NSWindow.didChangeOcclusionStateNotification
            NotificationCenter.default.removeObserver(self, name: name, object: nil)
            guard let window else { return }
            NotificationCenter.default.addObserver(self, selector: #selector(report), name: name, object: window)
            // Nicht mitten im Aufbau der Ansicht den Zustand ändern
            DispatchQueue.main.async { [weak self] in self?.report() }
        }

        @objc private func report() {
            guard let window else { return }
            changed?(window.occlusionState.contains(.visible))
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
