import SwiftUI

/// Versionen und Änderungen, neueste zuerst
let changelog: [(String, String, [String])] = [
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

/// Info-Fenster mit dem Änderungsverlauf
struct InfoView: View {
    @Environment(\.textScale) private var ts

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(appName) \(appVersion)").sf(TS.title3, .semibold)
                    Text("Zeigt in der Menüleiste, wann der Mac Ton abspielt.").sf(TS.callout).foregroundStyle(.secondary)
                }
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(changelog, id: \.0) { version, date, items in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(version) – \(date)").sf(TS.headline, .semibold)
                            ForEach(items, id: \.self) { item in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("•").foregroundStyle(Palette.accent)
                                    Text(item).fixedSize(horizontal: false, vertical: true)
                                }
                                .sf(TS.body)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 480 * ts, height: 360 * ts)
        .tint(Palette.accent)
    }
}
