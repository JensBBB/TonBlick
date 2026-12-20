import SwiftUI

/// Farben, die die App beim Start einmal setzt (`Theme.accent = Palette.accent` in `App.init`).
/// Die Bausteine lesen sie von hier, damit sie die Palette der App nicht kennen müssen.
public enum Theme {
    /// Akzentfarbe der App
    nonisolated(unsafe) public static var accent: Color = .accentColor
    /// Rot für Fehler und gefährliche Knöpfe
    nonisolated(unsafe) public static var bad: Color = .red
    /// Schriftfaktor für Fenster ohne `textScale` in der Umgebung (Apps mit eigener Schriftgröße wie `Typo.scale`)
    nonisolated(unsafe) public static var scale: CGFloat = 1
    /// Kapsel-Knöpfe im Einstellungsfenster (aus bei Apps mit eigenem Knopfstil)
    nonisolated(unsafe) public static var settingsPill = true
}
