# TonBlick – Entwicklung

Swift-Paket ohne Xcode-Projekt, StyleGuide: `../STYLEGUIDE.md`. Bundle-ID `local.tonblick`, `LSUIElement` (kein Dock,
kein Hauptfenster). Log `~/Library/Logs/TonBlick.log`, Einstellungen in den UserDefaults, Anmeldestart über den
LaunchAgent `local.tonblick` (nur aus `/Applications`).

## Aufbau

| Datei | Inhalt |
|-------|--------|
| `AudioWatcher.swift` | Core Audio (ab macOS 14.2, ohne Freigabe): `kAudioHardwarePropertyProcessObjectList`, je Prozess `IsRunningOutput`. Jede Sekunde; Browser-Hilfsprogramme werden über die Bundle-ID dem Browser zugeordnet. Hält „läuft“ 2 s nach, damit es beim Titelwechsel nicht flackert. |
| `NowPlaying.swift` + `Helper/NowPlaying.m` | Titel, Cover, Stand und Knöpfe über das private MediaRemote. Seit macOS 15.4 antwortet es nur Apple-Programmen, darum lädt `/usr/bin/perl` (von Apple signiert) die Bibliothek `NowPlaying.dylib` per DynaLoader: `tb_loop` schreibt jede Sekunde eine JSON-Zeile, `tb_cmd` schickt `TB_CMD` (2 Pause/Weiter, 4 Vor, 5 Zurück). Kann mit einem macOS-Update wegfallen; dann zeigt das Feld einen Hinweis. |
| `StatusIcon.swift` | `NSStatusItem` direkt über AppKit (Linksklick Feld, Rechtsklick Menü), Taktgeber nur bei Ton. |
| `MenuIcons.swift` | Schallplatte/Schallwelle selbst gezeichnet (kein passendes SF Symbol), 24 Bilder je Runde vorgerastert. |
| `NowPlayingPanel.swift` | SwiftUI-Feld im `NSPopover`. |
| `LevelMeter.swift` | Echter Pegel: Core-Audio-Tap (`CATapDescription`, ab 14.2) in einem privaten Aggregatgerät, FFT (vDSP) in 5 Bänder, selbstregelnde Verstärkung. Läuft nur, solange der Pegel zu sehen ist. Freigabe „Bildschirm- und Systemaudioaufnahme“ (`NSAudioCaptureUsageDescription`); kommt nichts an, zeichnet er wie die Welle. |

## Fallstricke

- **Rechenlast**: Jedes neue Bild in der Menüleiste kostet unter macOS 27 ein Layout und eine Aufnahme des
  Symbols, und zwar je Bildschirm einzeln (`_updateReplicants`). Darum 6 Bilder pro Sekunde (Pegel und Laufschrift 8), `MenuBarExtra` vermieden (baute die SwiftUI-Beschriftung je Bild neu)
  und Bilder vorgerastert. Etwa 7 % beim Abspielen, mit Pegel und Laufschrift etwa 14 %, ohne Ton nichts außer der Abfrage jede Sekunde.
- Ein geschlossenes SwiftUI-Einstellungsfenster lebt weiter: eine `TimelineView` darin zeichnet ohne `paused`
  dauernd weiter (kostete 8 %). Die Vorschau bewegt sich darum nur beim Zeigen.
- `shared` nicht in Combine-Abos im eigenen `init` benutzen: der erste Wert kommt sofort, `dispatch_once` stürzt ab.
- Einstellungen und Info sind eigene `NSWindow` mit `NSHostingController`: `showSettingsWindow:` öffnet die
  SwiftUI-Einstellungen seit macOS 14 nicht mehr (Menü tat nichts, 1.2.1), und die SwiftUI-Szene wurde nach
  dem Neustart wiederhergestellt. Die leere `Settings`-Szene bleibt nur wegen der Menübefehle.

## GitHub

Privates Repository `JensBBB/TonBlick`, Releases mit Zip der App (`ditto -c -k --keepParent`).
