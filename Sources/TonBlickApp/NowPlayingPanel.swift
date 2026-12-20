import SwiftUI

/// Feld beim Linksklick aufs Symbol, ähnlich der Live-Aktivität von macOS: Cover, Titel, Stand, Pegel, Knöpfe.
/// Bewegte Teile laufen nur, solange das Feld offen ist und Ton läuft.
struct NowPlayingPanel: View {
    @ObservedObject private var np = NowPlaying.shared
    @ObservedObject private var watcher = AudioWatcher.shared
    @ObservedObject private var fonts = FontScale.shared
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var vis = Visibility.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Farbe des Covers oder Moos
    private var tint: Color { prefs.coverColor ? np.coverColor.map { Color(nsColor: $0) } ?? Palette.accent : Palette.accent }
    /// Bewegung erlaubt (Feld offen, keine reduzierte Bewegung)
    private var moving: Bool { vis.panel && !reduceMotion }

    var body: some View {
        content
            .padding(16)
            .frame(width: 360 * fonts.value)
            .environment(\.textScale, fonts.value)
            .tint(tint)
            .environment(\.panelTint, tint)
            .environment(\.panelMoving, moving)
            .environment(\.panelVisible, vis.panel)
            .animation(.easeInOut(duration: 0.4), value: np.coverColor)
    }

    @ViewBuilder private var content: some View {
        if let t = np.track {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    BreathingCover(image: np.artwork, playing: np.playing, size: 96 * fonts.value)
                    VStack(alignment: .leading, spacing: 5) {
                        Marquee(text: t.title.isEmpty ? "Ohne Titel" : t.title, size: TS.title3, weight: .semibold)
                        if !t.artist.isEmpty {
                            Marquee(text: t.artist, size: TS.callout, weight: .medium, color: tint)
                        }
                        if let src = watcher.sources.first { SourceBadge(name: src).padding(.top, 2) }
                    }
                    Spacer(minLength: 0)
                }
                if t.duration != nil { ProgressLine(track: t, playing: np.playing) }
                if watcher.playing { StereoMeter() }
                controls.padding(.top, 2)
            }
        } else if watcher.playing {
            // Ton ohne Titel: Welle und das Programm, aus dem er kommt
            VStack(spacing: 10) {
                IdleWave()
                if let src = watcher.sources.first { SourceBadge(name: src, large: true) }
                Text(np.available ? "Ton läuft, aber ohne Titelangabe." : "Ton läuft. Titel lassen sich auf diesem Mac nicht lesen.")
                    .sf(TS.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                StereoMeter().padding(.horizontal, 30)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } else {
            // Stille: Platte steht, Tonarm ruht
            VStack(spacing: 10) {
                VinylRecord(size: 92, angle: -0.5)
                Text(np.available ? "Gerade läuft nichts" : "Titel lassen sich auf diesem Mac nicht lesen")
                    .sf(TS.headline, .semibold)
                Text("Sobald Musik oder ein Video läuft, steht es hier.")
                    .sf(TS.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    private var controls: some View {
        HStack(spacing: 22) {
            Spacer()
            RoundButton(symbol: "backward.fill", size: 38, help: "Zurück") { np.send(.previous) }
            RoundButton(symbol: np.playing ? "pause.fill" : "play.fill", size: 50, prominent: true,
                        help: np.playing ? "Pause" : "Weiter") { np.send(.toggle) }
            RoundButton(symbol: "forward.fill", size: 38, help: "Nächster Titel") { np.send(.next) }
            Spacer()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: np.playing)
    }
}

// MARK: Cover

/// Cover mit weichem Schatten und feinem Rand; beim Abspielen atmet es ganz leicht (4 Sekunden je Atemzug)
private struct BreathingCover: View {
    let image: NSImage?
    let playing: Bool
    let size: CGFloat
    @Environment(\.panelMoving) private var moving

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !(moving && playing))) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let scale = moving && playing ? 1 + 0.018 * (0.5 + 0.5 * sin(t * .pi / 2)) : 1
            art
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.28), radius: 12, y: 5)
                .scaleEffect(scale)
                .saturation(playing ? 1 : 0.7)
                .opacity(playing ? 1 : 0.85)
        }
        .animation(.easeInOut(duration: 0.5), value: playing)
    }

    @ViewBuilder private var art: some View {
        if let image {
            Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                Color(white: 0.16)
                VinylRecord(size: size * 0.78, arm: false)
            }
        }
    }
}

// MARK: Laufschrift

/// Einzeiliger Text; passt er nicht, läuft er langsam durch (24 pt/s, 2 s Pause am Anfang), Ränder weich ausgeblendet
private struct Marquee: View {
    let text: String
    let size: CGFloat
    var weight: Font.Weight = .regular
    var color: Color = .primary
    @Environment(\.panelMoving) private var moving
    @ViewState private var textW: CGFloat = 0
    @ViewState private var boxW: CGFloat = 0
    @ViewState private var start = Date()

    private static let speed: CGFloat = 24
    private static let gap: CGFloat = 36
    private static let hold: Double = 2

    private var overflow: Bool { boxW > 0 && textW > boxW + 1 }

    var body: some View {
        label.lineLimit(1).hidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GeometryReader { g in
                Color.clear.onAppear { boxW = g.size.width }.onChange(of: g.size.width) { _, w in boxW = w }
            })
            .overlay(alignment: .leading) {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !(overflow && moving))) { ctx in
                    let off = overflow && moving ? offset(at: ctx.date) : 0
                    HStack(spacing: Self.gap) {
                        label.fixedSize()
                            .background(GeometryReader { g in
                                Color.clear.onAppear { textW = g.size.width }.onChange(of: g.size.width) { _, w in textW = w }
                            })
                        if overflow { label.fixedSize() }
                    }
                    .offset(x: -off)
                    .frame(width: boxW > 0 ? boxW : nil, alignment: .leading)
                    .clipped()
                    .mask(fade(offset: off))
                }
            }
            .onChange(of: text) { _, _ in start = Date() }
            .help(text)
    }

    private var label: some View { Text(text).sf(size, weight).foregroundStyle(color) }

    private func offset(at date: Date) -> CGFloat {
        let cycle = Double(textW + Self.gap) / Double(Self.speed)
        let t = date.timeIntervalSince(start).truncatingRemainder(dividingBy: cycle + Self.hold)
        return CGFloat(max(0, t - Self.hold)) * Self.speed
    }

    /// Weicher Rand rechts, links erst sobald der Text läuft
    @ViewBuilder private func fade(offset: CGFloat) -> some View {
        if overflow {
            let edge: CGFloat = 14
            HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: min(edge, offset))
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: edge)
            }
        } else {
            Color.black
        }
    }
}

/// Plakette mit Symbol und Namen des Programms, aus dem der Ton kommt
private struct SourceBadge: View {
    let name: String
    var large = false

    var body: some View {
        HStack(spacing: 5) {
            if let icon = AppIcons.icon(name) {
                Image(nsImage: icon).resizable().frame(width: large ? 20 : 14, height: large ? 20 : 14)
            } else {
                Image(systemName: "speaker.wave.2.fill").sf(large ? TS.callout : TS.caption2)
            }
            Text(name).sf(large ? TS.headline : TS.caption, large ? .semibold : .medium).lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, large ? 10 : 7)
        .padding(.vertical, large ? 5 : 3)
        .background(Capsule().fill(Color.secondary.opacity(0.12)))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5))
    }
}

// MARK: Fortschritt

/// Fortschritt: gespielter Teil als ruhige Welle in der Coverfarbe, der Rest flach; Zeiten in fester Breite
private struct ProgressLine: View {
    let track: NowPlaying.Track
    let playing: Bool
    @Environment(\.panelTint) private var tint
    @Environment(\.panelMoving) private var moving

    var body: some View {
        // Bewegt 30 Bilder pro Sekunde, sonst reicht ein Bild pro Sekunde für die Zeiten
        TimelineView(.animation(minimumInterval: moving && playing ? 1 / 30 : 1, paused: !vis)) { ctx in
            let pos = track.position(at: ctx.date) ?? 0
            let dur = track.duration ?? 0
            let frac = dur > 0 ? min(1, max(0, pos / dur)) : 0
            let phase = moving && playing ? ctx.date.timeIntervalSinceReferenceDate * 2.2 : 0
            VStack(spacing: 5) {
                Canvas { c, size in
                    let mid = size.height / 2
                    let played = size.width * frac
                    var rest = Path()
                    rest.move(to: CGPoint(x: played, y: mid)); rest.addLine(to: CGPoint(x: size.width, y: mid))
                    c.stroke(rest, with: .color(.secondary.opacity(0.25)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    guard played > 1 else { return }
                    var wave = Path()
                    let amp: CGFloat = playing ? 2.6 : 1.2
                    for x in stride(from: 0, through: played, by: 1) {
                        // Am Anfang und zum Punkt hin flach auslaufen
                        let env = min(1, x / 8, (played - x) / 10)
                        let y = mid + sin(x / 15 * 2 * .pi - phase) * amp * max(0, env)
                        x == 0 ? wave.move(to: CGPoint(x: x, y: y)) : wave.addLine(to: CGPoint(x: x, y: y))
                    }
                    c.stroke(wave, with: .color(tint), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                    c.fill(Path(ellipseIn: CGRect(x: played - 4, y: mid - 4, width: 8, height: 8)), with: .color(tint))
                }
                .frame(height: 12)
                HStack {
                    Text(Self.time(pos)); Spacer(); Text("−" + Self.time(max(0, dur - pos)))
                }
                .sf(TS.caption2, .medium, .monospaced).foregroundStyle(.secondary)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: playing)
    }

    @Environment(\.panelVisible) private var vis

    /// „3:07“ bzw. „1:02:15“
    static func time(_ s: Double) -> String {
        let t = Int(s.rounded(.down))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
    }
}

// MARK: Pegel

/// Schmaler Stereo-Pegel aus dem LevelMeter: grün, gelb, rot, mit Spitzenmarke
private struct StereoMeter: View {
    @Environment(\.panelMoving) private var moving
    @Environment(\.panelVisible) private var vis

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !vis)) { _ in
            let l = LevelMeter.shared.stereoLevels
            VStack(spacing: 2.5) {
                bar("L", level: l.left, peak: l.peakLeft)
                bar("R", level: l.right, peak: l.peakRight)
            }
        }
        .accessibilityLabel("Stereo-Pegel")
    }

    private static let gradient = LinearGradient(stops: [
        .init(color: .green, location: 0), .init(color: .green, location: 0.62),
        .init(color: .yellow, location: 0.8), .init(color: .red, location: 1),
    ], startPoint: .leading, endPoint: .trailing)

    private func bar(_ name: String, level: Double, peak: Double) -> some View {
        HStack(spacing: 6) {
            Text(name).sf(TS.caption2 - 1, .semibold, .monospaced).foregroundStyle(.tertiary).frame(width: 8)
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.14))
                    Self.gradient.frame(width: w).mask(alignment: .leading) {
                        Capsule().frame(width: max(0, w * level))
                    }
                    if peak > 0.02 {
                        Self.gradient.frame(width: w).mask(alignment: .leading) {
                            Capsule().frame(width: 2.5).offset(x: max(0, w * peak - 2.5))
                        }
                    }
                }
            }
            .frame(height: 3.5)
        }
    }
}

/// Bewegte Welle, wenn Ton ohne Titel läuft
private struct IdleWave: View {
    @Environment(\.panelMoving) private var moving

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { ctx in
            let t = moving ? ctx.date.timeIntervalSinceReferenceDate : 0
            HStack(alignment: .center, spacing: 5) {
                ForEach(0..<9, id: \.self) { i in
                    let h = 0.25 + 0.75 * abs(sin(t * (1.6 + Double(i % 4) * 0.45) + Double(i) * 0.8))
                    Capsule().fill(Palette.accent.opacity(0.55 + 0.45 * h)).frame(width: 6, height: 8 + 40 * h)
                }
            }
            .frame(height: 50)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Knöpfe

/// Runder Symbolknopf (mindestens 32 pt): Play/Pause voller Kreis in der Coverfarbe, die anderen aus Glas.
/// Federt beim Drücken; Play und Pause gehen weich ineinander über.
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
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .frame(width: size, height: size)
                .background { background }
                .contentShape(Circle())
        }
        .buttonStyle(SpringPress())
        .onHover { hover = $0 }
        .help(help)
        .accessibilityLabel(help)
    }

    @ViewBuilder private var background: some View {
        if prominent {
            Circle().fill(tint)
                .overlay(Circle().fill(.white.opacity(hover ? 0.12 : 0)))
                .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
        } else {
            Color.clear.glassCapsule(interactive: true)
                .overlay(Circle().fill(Color.primary.opacity(hover ? 0.06 : 0)))
        }
    }
}

/// Knopf gibt beim Drücken nach und federt zurück
private struct SpringPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

// MARK: Umgebung

/// Farbe des Felds (aus dem Cover) für die Unteransichten
private struct PanelTintKey: EnvironmentKey { static let defaultValue: Color = Palette.accent }
private struct PanelMovingKey: EnvironmentKey { static let defaultValue = false }
private struct PanelVisibleKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var panelTint: Color {
        get { self[PanelTintKey.self] }
        set { self[PanelTintKey.self] = newValue }
    }
    /// Bewegung erlaubt: Feld offen und keine reduzierte Bewegung
    var panelMoving: Bool {
        get { self[PanelMovingKey.self] }
        set { self[PanelMovingKey.self] = newValue }
    }
    /// Feld offen (Zeiten und Pegel laufen auch bei reduzierter Bewegung)
    var panelVisible: Bool {
        get { self[PanelVisibleKey.self] }
        set { self[PanelVisibleKey.self] = newValue }
    }
}
