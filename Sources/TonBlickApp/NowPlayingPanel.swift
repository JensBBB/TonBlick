import SwiftUI

/// Feld beim Linksklick aufs Symbol, ähnlich der Live-Aktivität von macOS: Cover, Titel, Stand, Knöpfe
struct NowPlayingPanel: View {
    @ObservedObject private var np = NowPlaying.shared
    @ObservedObject private var watcher = AudioWatcher.shared
    @ObservedObject private var fonts = FontScale.shared
    @ObservedObject private var prefs = Prefs.shared

    /// Farbe des Covers oder Moos
    private var tint: Color { prefs.coverColor ? np.coverColor.map { Color(nsColor: $0) } ?? Palette.accent : Palette.accent }

    var body: some View {
        content
            .padding(16)
            .frame(width: 330 * fonts.value)
            .environment(\.textScale, fonts.value)
            .tint(tint)
            .environment(\.panelTint, tint)
            .animation(.easeInOut(duration: 0.4), value: np.coverColor)
    }

    @ViewBuilder private var content: some View {
        if let t = np.track {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    cover
                    VStack(alignment: .leading, spacing: 3) {
                        Text(t.title.isEmpty ? "Ohne Titel" : t.title).sf(TS.headline, .semibold).lineLimit(2)
                        if !t.artist.isEmpty { Text(t.artist).sf(TS.callout).foregroundStyle(.secondary).lineLimit(1) }
                        if let src = source { Text(src).sf(TS.caption).foregroundStyle(.tertiary).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                }
                if t.duration != nil { ProgressLine(track: t) }
                controls
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "music.note").font(.system(size: 30)).foregroundStyle(Palette.accent)
                Text(np.available ? "Gerade läuft nichts" : "Titel lassen sich auf diesem Mac nicht lesen")
                    .sf(TS.headline, .semibold)
                Text(watcher.playing ? "Ton kommt von \(watcher.sources.joined(separator: ", ")), aber ohne Titelangabe." :
                        "Sobald Musik oder ein Video läuft, steht es hier.")
                    .sf(TS.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    /// Programm, aus dem der Ton kommt (laut Core Audio)
    private var source: String? { watcher.sources.isEmpty ? nil : watcher.sources.joined(separator: ", ") }

    private var cover: some View {
        Group {
            if let img = np.artwork {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Palette.accent.opacity(0.18)
                    Image(systemName: "music.note").font(.system(size: 26)).foregroundStyle(Palette.accent)
                }
            }
        }
        .frame(width: 64 * fonts.value, height: 64 * fonts.value)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.08)))
    }

    private var controls: some View {
        HStack(spacing: 22) {
            Spacer()
            RoundButton(symbol: "backward.fill", size: 36, help: "Zurück") { np.send(.previous) }
            RoundButton(symbol: np.playing ? "pause.fill" : "play.fill", size: 46, prominent: true,
                        help: np.playing ? "Pause" : "Weiter") { np.send(.toggle) }
            RoundButton(symbol: "forward.fill", size: 36, help: "Nächster Titel") { np.send(.next) }
            Spacer()
        }
    }
}

/// Fortschritt mit Zeiten, läuft jede Sekunde weiter
private struct ProgressLine: View {
    let track: NowPlaying.Track
    @Environment(\.panelTint) private var tint

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let pos = track.position(at: ctx.date) ?? 0
            let dur = track.duration ?? 0
            VStack(spacing: 4) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.18))
                        Capsule().fill(tint).frame(width: dur > 0 ? g.size.width * min(1, pos / dur) : 0)
                    }
                }
                .frame(height: 4)
                HStack {
                    Text(Self.time(pos)); Spacer(); Text("−" + Self.time(max(0, dur - pos)))
                }
                .sf(TS.caption2).monospacedDigit().foregroundStyle(.secondary)
            }
        }
    }

    /// „3:07“ bzw. „1:02:15“
    static func time(_ s: Double) -> String {
        let t = Int(s.rounded(.down))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
    }
}

/// Runder Symbolknopf (mindestens 32 pt), der mittlere im Akzent
private struct RoundButton: View {
    let symbol: String
    let size: CGFloat
    var prominent = false
    let help: String
    let action: () -> Void
    @ViewState private var hover = false
    @Environment(\.panelTint) private var tint

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .frame(width: size, height: size)
                .background(Circle().fill(prominent ? AnyShapeStyle(tint) : AnyShapeStyle(Color.secondary.opacity(hover ? 0.24 : 0.14))))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// Farbe des Felds (aus dem Cover) für die Unteransichten
private struct PanelTintKey: EnvironmentKey { static let defaultValue: Color = Palette.accent }
extension EnvironmentValues {
    var panelTint: Color {
        get { self[PanelTintKey.self] }
        set { self[PanelTintKey.self] = newValue }
    }
}
