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
| `NowPlayingPanel.swift` | SwiftUI-Feld im `NSPopover`: atmendes Cover, Laufschrift, Wellen-Fortschritt, Stereo-Pegel, federnde Knöpfe. Bewegt nur, solange das Feld offen ist (`Visibility.panel`, über `NSPopoverDelegate`). |
| `Parts.swift` | `Visibility` (welches Fenster offen ist; bewegte Ansichten pausieren sonst), `AppIcons` (Programmsymbole nach Namen), `VinylRecord` (Platte mit Tonarm für Feld und Info). |
| `LevelMeter.swift` | Echter Pegel: Core-Audio-Tap (`CATapDescription`, ab 14.2) in einem privaten Aggregatgerät ohne Untergeräte (sonst stünde das Mikrofon eines Headsets mit drin), FFT (vDSP, 2048 Werte) in 9 logarithmische Bänder 40 Hz–16 kHz, selbstregelnde Verstärkung. Läuft nur, solange der Pegel zu sehen ist. Freigabe „Bildschirm- und Systemaudioaufnahme“ (`NSAudioCaptureUsageDescription`); kommt nichts an, zeichnet er wie die Welle. |

## Fallstricke

- **Rechenlast**: Jedes neue Bild in der Menüleiste kostet unter macOS 27 ein Layout und eine Aufnahme des
  Symbols, und zwar je Bildschirm einzeln (`_updateReplicants`). Darum 6 Bilder pro Sekunde (nur die laufende Laufschrift 8, höchstens zwei Durchläufe je Stück), `MenuBarExtra` vermieden (baute die SwiftUI-Beschriftung je Bild neu)
  und Bilder vorgerastert. Etwa 7 % beim Abspielen, mit Pegel und Laufschrift etwa 14 %, ohne Ton nichts außer der Abfrage jede Sekunde.
  Gemessen am 25.12.2026: Fast alles davon ist diese Aufnahme durch macOS, nicht das Zeichnen oder der Ton. Größere Tonpuffer (2048 statt
  512 Werte) und keine FFT beim Stereo-Pegel brachten nur 11,1 → 10,3 % und wurden verworfen. Weniger Last gibt es nur über weniger Bilder.
- Ein geschlossenes SwiftUI-Einstellungsfenster lebt weiter: eine `TimelineView` darin zeichnet ohne `paused`
  dauernd weiter (kostete 8 %), und bewegte Bilder unter dem Mauszeiger lassen macOS den Zeiger bei jedem Bild
  neu bauen (mit vergrößertem Zeiger über 30 %). Die Vorschau der Symbole hält darum unter dem Zeiger an.
- Bewegte Ansichten (`TimelineView`) in Feld, Einstellungen und Info pausieren über `Visibility`, sobald das Fenster
  zu ist. Die Symbol-Vorschau in den Einstellungen läuft mit 10 Bildern pro Sekunde und hält an, solange der
  Mauszeiger auf der Kachel steht. Der Stereo-Pegel im Feld startet den Tap auch dann, wenn das Symbol kein Pegel ist.
- `shared` nicht in Combine-Abos im eigenen `init` benutzen: der erste Wert kommt sofort, `dispatch_once` stürzt ab.
- Einstellungen und Info sind eigene `NSWindow` mit `NSHostingController`: `showSettingsWindow:` öffnet die
  SwiftUI-Einstellungen seit macOS 14 nicht mehr (Menü tat nichts, 1.2.1), und die SwiftUI-Szene wurde nach
  dem Neustart wiederhergestellt. Die leere `Settings`-Szene bleibt nur wegen der Menübefehle.

## Signatur

`./setup-signing.sh` legt einmalig das Zertifikat „TonBlick Signing“ an. Ohne feste Signatur hält macOS jede neue
Fassung für eine andere App und vergisst die Freigabe „Bildschirm- und Systemaudioaufnahme“ (Pegel stumm).

## GitHub

Privates Repository `JensBBB/TonBlick`, Releases mit Zip der App (`ditto -c -k --keepParent`).
