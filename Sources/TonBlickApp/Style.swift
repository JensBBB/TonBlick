import SwiftUI
// Gemeinsame Bausteine (ViewState, Knöpfe, Schriftgröße, Einstellungsrahmen …) für die ganze App sichtbar
@_exported import Baukasten

/// Farben der App: Akzent Moos, sonst Systemfarben
enum Palette {
    static let accent = Color(nsColor: NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.66, green: 0.73, blue: 0.32, alpha: 1)   // #a8bb52
            : NSColor(red: 0.48, green: 0.55, blue: 0.18, alpha: 1)   // #7a8b2e
    })
    static let on   = Color.green
    static let off  = Color.secondary.opacity(0.4)
    static let warn = Color.orange
    static let bad  = Color.red
}
