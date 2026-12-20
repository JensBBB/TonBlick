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
                HStack(spacing: 12) {
                    ForEach(MenuSymbol.allCases, id: \.self) { s in
                        SymbolTile(symbol: s, tempo: prefs.tempo, selected: prefs.symbol == s) { prefs.symbol = s }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                Picker("Tempo", selection: $prefs.tempo) {
                    ForEach(Tempo.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Spielt der Mac Ton ab, ob Musik, Video im Browser oder Anruf, bewegt sich das Symbol. Ohne Ton steht es still. Der echte Pegel folgt der Musik mit neun Balken (Bass links, Höhen rechts), der Stereo-Pegel zeigt links und rechts als zwei Balken in Grün, Gelb und Rot; dafür fragt macOS einmal nach der Freigabe „Bildschirm- und Systemaudioaufnahme“. TonBlick hört nur mit und speichert nichts.")
                    .sf(TS.caption).foregroundStyle(.secondary)
                Toggle("Mit dunklem Hintergrund", isOn: $prefs.background)
                Toggle("Farbe aus dem Cover übernehmen", isOn: $prefs.coverColor).disabled(!prefs.background)
                Toggle("Cover neben dem Symbol zeigen", isOn: $prefs.showCover).disabled(!prefs.background)
                Toggle("Titel als Laufschrift zeigen", isOn: $prefs.showTitle).disabled(!prefs.background)
                Text("Das Symbol steht in einer dunklen Kapsel wie die Live-Aktivität von macOS. Beim Abspielen nimmt es die kräftigste Farbe des Covers an, ohne Cover Moos; links daneben steht auf Wunsch das Cover, rechts der Titel, der bei langen Namen bei jedem neuen Stück zweimal durchläuft und dann stehen bleibt. Das alles geht nur mit Kapsel.")
                    .sf(TS.caption).foregroundStyle(.secondary)
            }
            Section("Bewegung") {
                Text("Die Kacheln oben zeigen das gewählte Tempo. Bei „Bewegung reduzieren“ in den Bedienungshilfen steht das Symbol still und zeigt laufenden Ton nur durch sein Aussehen.")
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

/// Große Auswahlkachel mit laufender Vorschau im gewählten Tempo, auf dunkler Fläche wie in der Kapsel.
/// Die Vorschau hält an, solange der Mauszeiger darauf steht: bewegte Bilder unter dem Zeiger lassen macOS
/// den Zeiger bei jedem Bild neu aufbauen (mit vergrößertem Zeiger über 30 % Rechenzeit). Sie läuft nur bei
/// offenem Fenster und mit 10 Bildern pro Sekunde.
private struct SymbolTile: View {
    let symbol: MenuSymbol
    let tempo: Tempo
    let selected: Bool
    let action: () -> Void
    @Environment(\.textScale) private var ts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var vis = Visibility.shared
    @ViewState private var hover = false

    private static let bright = Color(red: 0.66, green: 0.73, blue: 0.32)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                TimelineView(.animation(minimumInterval: 1 / 10, paused: !vis.settings || hover || reduceMotion)) { ctx in
                    let t = reduceMotion ? 0.3 : ctx.date.timeIntervalSinceReferenceDate
                    let phase = (t * tempo.factor).truncatingRemainder(dividingBy: 2)
                    Image(nsImage: MenuIcons.image(symbol, phase: phase, playing: true, size: 40))
                        .renderingMode(.template)
                        .foregroundStyle(selected ? Self.bright : Color.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 64 * ts)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(white: 0.1)))
                VStack(spacing: 1) {
                    Text(symbol.title).sf(TS.body, selected ? .semibold : .regular)
                    Text(selected ? "Tempo: \(tempo.title)" : " ").sf(TS.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(width: 128 * ts)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? Palette.accent.opacity(0.14) : Color.secondary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? Palette.accent : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
            .scaleEffect(hover ? 1.02 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hover)
            .animation(.easeInOut(duration: 0.2), value: selected)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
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
