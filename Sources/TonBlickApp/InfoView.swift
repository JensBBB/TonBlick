import SwiftUI

/// Versionen und Änderungen, neueste zuerst
let changelog: [(String, String, [String])] = [
    ("1.6.0", "22.12.2026", ["Hell/Dunkel: Im Menü (Rechtsklick aufs Symbol) unter „Darstellung“ Wie System, Hell oder Dunkel wählen, die Wahl bleibt gespeichert."]),
    ("1.5.0", "20.12.2026", ["Neues Symbol „Stereo-Pegel“: links und rechts als zwei Balken in Grün, Gelb und Rot, mit Spitzenmarke, direkt in der Menüleiste."]),
    ("1.4.0", "20.12.2026", [
        "Feld: großes Cover (96 Punkte) mit weichem Schatten und feinem Rand, das beim Abspielen leicht atmet.",
        "Lange Titel laufen langsam durch, der Interpret steht in der Coverfarbe, die Quelle als Plakette mit dem Symbol des Programms.",
        "Fortschritt: Der gespielte Teil schwingt als ruhige Welle in der Coverfarbe, der Rest bleibt flach; Zeiten in fester Breite, Restzeit mit Minus.",
        "Knöpfe: Pause/Weiter als voller Kreis in der Coverfarbe, Zurück und Vor aus Glas; sie federn beim Drücken, Play und Pause gehen weich ineinander über.",
        "Schmaler Stereo-Pegel unter dem Fortschritt (grün, gelb, rot) mit Spitzenmarke.",
        "Ohne Ton eine stille Schallplatte mit Tonarm; Ton ohne Titel zeigt eine Welle und das Programm.",
        "Menüleiste: Kapsel sauber ausgerichtet, Laufschrift an den Rändern weich ausgeblendet; angehaltene Stücke blasser mit Pause-Zeichen.",
        "Einstellungen: Symbole als große Kacheln mit laufender Vorschau im gewählten Tempo.",
        "Infofenster mit drehender Platte, Version als Kapsel und Änderungen als Zeitleiste.",
    ]),
    ("1.3.3", "19.12.2026", ["Echter Pegel breiter (24 statt 17 Punkte), die neun Balken sind dadurch kräftiger."]),
    ("1.3.2", "19.12.2026", ["Echter Pegel mit neun schmalen statt fünf Balken, von tiefem Bass (40 Hz) bis zu den Höhen (16 kHz), Bass genauer."]),
    ("1.3.1", "19.12.2026", ["Echter Pegel sparsamer: 6 statt 8 Bilder pro Sekunde.", "Beim Start öffnet sich kein leeres Fenster mehr.", "Pegel hört nur noch den reinen Ausgabeton mit, ohne das Ausgabegerät (Headsets haben ein Mikrofon).", "Ohne Cover stehen Symbol und Titel links in der Kapsel statt mittig.", "Einstellungen: Die Vorschau der Symbole steht still; bewegt kostete sie unter dem Mauszeiger viel Rechenzeit."]),
    ("1.3.0", "19.12.2026", [
        "Neues Symbol „Echter Pegel“: fünf Balken folgen der laufenden Musik, Bass links, Höhen rechts. macOS fragt dafür einmal nach der Freigabe „Bildschirm- und Systemaudioaufnahme“.",
        "Titel als Laufschrift: Die Kapsel wird breiter und zeigt Künstler und Titel; lange Namen laufen bei jedem neuen Stück zweimal durch und bleiben dann am Anfang stehen (spart Rechenzeit). Abschaltbar unter Einstellungen › Anzeige.",
    ]),
    ("1.2.2", "19.12.2026", ["Die Knöpfe Zurück, Pause/Weiter und Vor im Feld wirken jetzt."]),
    ("1.2.1", "19.12.2026", ["Einstellungen lassen sich wieder über das Menü öffnen."]),
    ("1.2.0", "19.12.2026", [
        "Cover in der Menüleiste: Links in der Kapsel steht ein kleines Bild des laufenden Stücks, rechts daneben das Symbol. In der Pause blasser. Abschaltbar unter Einstellungen › Anzeige.",
    ]),
    ("1.1.0", "19.12.2026", [
        "Farbe aus dem Cover: Beim Abspielen nimmt das Symbol in der Kapsel die kräftigste Farbe des Covers an, ebenso Fortschritt und Pause-Knopf im Feld. Abschaltbar unter Einstellungen › Anzeige.",
    ]),
    ("1.0.0", "19.12.2026", [
        "Erste Fassung: Symbol in der Menüleiste, das sich bewegt, sobald der Mac Ton abspielt – Musik, Videos im Browser, Anrufe.",
        "Wählbar: Schallplatte (dreht sich) oder Schallwelle (schwingt wie ein Pegel), dunkle Kapsel als Hintergrund wie die Live-Aktivität, Tempo, ohne Ton still zeigen oder ausblenden.",
        "Linksklick aufs Symbol: Cover, Titel, Künstler und Stand des laufenden Stücks mit den Knöpfen Zurück, Pause/Weiter und Vor. Rechtsklick: Menü.",
        "Startet auf Wunsch beim Anmelden.",
    ]),
]

/// Info-Fenster: App-Symbol mit drehender Platte, Version als Kapsel, Änderungen als Zeitleiste
struct InfoView: View {
    @Environment(\.textScale) private var ts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var vis = Visibility.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                // Platte schaut hinter dem Symbol hervor und dreht sich (33 Umdrehungen pro Minute)
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !vis.info || reduceMotion)) { ctx in
                    let angle = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate * 2 * .pi * 33 / 60
                    ZStack(alignment: .leading) {
                        VinylRecord(size: 54, angle: angle, arm: false).offset(x: 24)
                        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 58, height: 58)
                            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                    }
                    .frame(width: 82, height: 58, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(appName).sf(TS.title2, .semibold)
                        Text(appVersion).sf(TS.caption, .semibold, .monospaced)
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Capsule().fill(Palette.accent.opacity(0.15)))
                    }
                    Text("Zeigt in der Menüleiste, wann der Mac Ton abspielt.").sf(TS.callout).foregroundStyle(.secondary)
                }
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(changelog.enumerated()), id: \.element.0) { i, entry in
                        TimelineEntry(version: entry.0, date: entry.1, items: entry.2, first: i == 0, last: i == changelog.count - 1)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 500 * ts, height: 420 * ts)
        .tint(Palette.accent)
    }
}

/// Ein Eintrag der Zeitleiste: Punkt auf einer senkrechten Linie, daneben Version, Datum und Änderungen
private struct TimelineEntry: View {
    let version: String
    let date: String
    let items: [String]
    let first: Bool
    let last: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(version).sf(TS.headline, .semibold, .monospaced)
                Text(date).sf(TS.caption).foregroundStyle(.secondary)
            }
            ForEach(items, id: \.self) { item in
                Text(item).sf(TS.body).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, last ? 0 : 18)
        .padding(.leading, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Linie läuft durch alle Einträge (als Hintergrund, so hat sie die Höhe des Eintrags); neueste Version gefüllt
        .background(alignment: .topLeading) {
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Color.clear.frame(height: first ? 9 : 0)
                    if last { Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 2, height: 9) }
                    else { Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 2) }
                    if last { Spacer(minLength: 0) }
                }
                Circle()
                    .fill(first ? Palette.accent : Color(nsColor: .windowBackgroundColor))
                    .overlay(Circle().strokeBorder(Palette.accent, lineWidth: 2))
                    .frame(width: 12, height: 12)
                    .padding(.top, 3)
            }
            .frame(width: 14)
        }
    }
}
