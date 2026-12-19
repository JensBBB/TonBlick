import SwiftUI

/// Bereiche der Einstellungen
enum SettingsPane: String, SettingsArea {
    case display, general
    var title: String { self == .display ? "Anzeige" : "Allgemein" }
    var icon: String { self == .display ? "waveform" : "gearshape" }
    var color: Color { self == .display ? .indigo : .gray }
}

struct SettingsView: View {
    @ViewState private var pane: SettingsPane = .display
    @Environment(\.textScale) private var ts

    var body: some View {
        SettingsShell(selection: $pane, scale: ts) { pane in
            switch pane {
            case .display: DisplayPane()
            case .general: GeneralPane()
            }
        }
    }
}

// MARK: Anzeige

private struct DisplayPane: View {
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        Form {
            Section("Symbol in der Menüleiste") {
                HStack(spacing: 14) {
                    ForEach(MenuSymbol.allCases, id: \.self) { s in SymbolTile(symbol: s, selected: prefs.symbol == s) { prefs.symbol = s } }
                }
                .padding(.vertical, 4)
                Text("Spielt der Mac Ton ab, ob Musik, Video im Browser oder Anruf, bewegt sich das Symbol. Ohne Ton steht es still. Der echte Pegel folgt der Musik (Bass links, Höhen rechts); dafür fragt macOS einmal nach der Freigabe „Bildschirm- und Systemaudioaufnahme“. TonBlick hört nur mit und speichert nichts.")
                    .sf(TS.caption).foregroundStyle(.secondary)
                Toggle("Mit dunklem Hintergrund", isOn: $prefs.background)
                Toggle("Farbe aus dem Cover übernehmen", isOn: $prefs.coverColor).disabled(!prefs.background)
                Toggle("Cover neben dem Symbol zeigen", isOn: $prefs.showCover).disabled(!prefs.background)
                Toggle("Titel als Laufschrift zeigen", isOn: $prefs.showTitle).disabled(!prefs.background)
                Text("Das Symbol steht in einer dunklen Kapsel wie die Live-Aktivität von macOS. Beim Abspielen nimmt es die kräftigste Farbe des Covers an, ohne Cover Moos; links daneben steht auf Wunsch das Cover, rechts der Titel, der bei langen Namen bei jedem neuen Stück zweimal durchläuft und dann stehen bleibt. Das alles geht nur mit Kapsel.")
                    .sf(TS.caption).foregroundStyle(.secondary)
            }
            Section("Bewegung") {
                Picker("Tempo", selection: $prefs.tempo) {
                    ForEach(Tempo.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text("Bei „Bewegung reduzieren“ in den Bedienungshilfen steht das Symbol still und zeigt laufenden Ton nur durch sein Aussehen.")
                    .sf(TS.caption).foregroundStyle(.secondary)
            }
            Section("Ohne Ton") {
                Picker("Anzeige", selection: $prefs.silent) {
                    ForEach(SilentMode.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text("Ausgeblendet erscheint das Symbol erst, wenn Ton läuft. Die Einstellungen erreichst du dann, indem du TonBlick im Ordner „Programme“ noch einmal öffnest.")
                    .sf(TS.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// Auswahlkachel mit bewegter Vorschau
private struct SymbolTile: View {
    let symbol: MenuSymbol
    let selected: Bool
    let action: () -> Void
    @Environment(\.textScale) private var ts
    @ObservedObject private var prefs = Prefs.shared
    /// Vorschau nur beim Zeigen bewegen: ein geschlossenes Einstellungsfenster lebt weiter und würde sonst dauernd zeichnen
    @ViewState private var visible = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                TimelineView(.animation(minimumInterval: 1.0 / 10, paused: !visible)) { ctx in
                    let phase = ctx.date.timeIntervalSinceReferenceDate * prefs.tempo.factor
                    Image(nsImage: MenuIcons.image(symbol, phase: phase, playing: true, size: 44))
                        .renderingMode(.template)
                        .foregroundStyle(selected ? Palette.accent : .secondary)
                }
                .frame(width: 44, height: 44)
                Text(symbol.title).sf(TS.body, selected ? .semibold : .regular)
            }
            .frame(width: 120 * ts, height: 96 * ts)
            .background(RoundedRectangle(cornerRadius: 12).fill(selected ? Palette.accent.opacity(0.14) : Color.secondary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? Palette.accent : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onHover { visible = $0 }
    }
}

// MARK: Allgemein

private struct GeneralPane: View {
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        Form {
            Section("Start") {
                Toggle("Beim Anmelden starten", isOn: $prefs.loginStart)
                Text("TonBlick startet dann still mit dem Mac und zeigt nur das Symbol oben in der Leiste.")
                    .sf(TS.caption).foregroundStyle(.secondary)
            }
            FontScaleSection()
            Section("Über") {
                LabeledContent("Version", value: appVersion)
            }
        }
        .formStyle(.grouped)
    }
}
