import SwiftUI

// Bausteine für Filterleiste und gruppierte Listen (siehe StyleGuide „Filterleiste“ und „Listen und Tabellen“)

/// Filter-Chip: Kapsel 32 pt, gewählt im Akzent
public struct FilterChip: View {
    let title: String
    var color: Color? = nil
    /// SF Symbol statt des Farbpunkts (in `color`, sonst im Akzent)
    var icon: String? = nil
    let selected: Bool
    let action: () -> Void

    public init(title: String, color: Color? = nil, icon: String? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title; self.color = color; self.icon = icon; self.selected = selected; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon).foregroundStyle(color ?? Theme.accent).imageScale(.small)
                } else if let color {
                    Circle().fill(color).frame(width: 8, height: 8)
                }
                Text(title).lineLimit(1)
            }
            .fixedSize()
            .padding(.horizontal, 14).frame(height: 32)
            .background(Capsule().fill(selected ? Theme.accent.opacity(0.18) : Color.secondary.opacity(0.10)))
            .overlay(Capsule().stroke(selected ? Theme.accent.opacity(0.6) : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Suchfeld als Kapsel mit Lupe und Löschknopf
public struct SearchCapsule: View {
    @Binding var text: String
    var width: CGFloat = 220

    public init(text: Binding<String>, width: CGFloat = 220) { _text = text; self.width = width }

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Suchen", text: $text).textFieldStyle(.plain)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain).help("Suche löschen")
            }
        }
        .padding(.horizontal, 12).frame(width: width, height: 32)
        .background(Capsule().fill(Color.secondary.opacity(0.10)))
    }
}

/// Sortierung als Kapsel-Menü
public struct SortCapsule: View {
    @Binding var selection: String
    let options: [(String, String)]

    public init(selection: Binding<String>, options: [(String, String)]) { _selection = selection; self.options = options }

    public var body: some View {
        Menu {
            Picker("Sortieren", selection: $selection) {
                ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
            }
            .pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.arrow.down").foregroundStyle(.secondary)
                Text(options.first { $0.0 == selection }?.1 ?? options.first?.1 ?? "")
                Image(systemName: "chevron.down").sf(TS.caption, .semibold).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).frame(height: 32)
            .background(Capsule().fill(Color.secondary.opacity(0.10)))
            .contentShape(Capsule())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
        .help("Sortierung innerhalb jeder Gruppe")
    }
}

/// Pfeil zum Auf- und Zuklappen einer Gruppe
public struct FoldChevron: View {
    let open: Bool
    public init(open: Bool) { self.open = open }
    public var body: some View {
        Image(systemName: "chevron.right")
            .sf(11, .semibold).foregroundStyle(.secondary)
            .rotationEffect(.degrees(open ? 90 : 0))
            .frame(width: 14)
    }
}

/// Zugeklappte Gruppen als Text in den UserDefaults (bleibt über Neustarts erhalten)
public struct FoldState {
    public var raw: String
    public init(raw: String) { self.raw = raw }
    var set: Set<String> { Set(raw.split(separator: ",").map(String.init)) }
    public func isOpen(_ id: String) -> Bool { !set.contains(id) }
    public func toggled(_ id: String) -> String {
        var s = set
        if s.contains(id) { s.remove(id) } else { s.insert(id) }
        return s.sorted().joined(separator: ",")
    }
}

/// Zeilenhintergrund: Streifen, Darüberfahren, Auswahl
public struct RowBackground: View {
    var striped = false
    var hover = false
    var selected = false
    public init(striped: Bool = false, hover: Bool = false, selected: Bool = false) {
        self.striped = striped; self.hover = hover; self.selected = selected
    }
    public var body: some View {
        RoundedRectangle(cornerRadius: 6).fill(
            selected ? Theme.accent.opacity(0.22) : hover ? Color.primary.opacity(0.07)
                : striped ? Color.primary.opacity(0.035) : .clear)
    }
}

extension View {
    /// Kasten einer Gruppe wie eine Card – mit `cardGlow` dieselbe halbdurchsichtige Fläche wie die Karten
    public func groupBox() -> some View {
        modifier(GroupBoxSurface())
    }
}

private struct GroupBoxSurface: ViewModifier {
    @Environment(\.cardGlow) private var glow
    func body(content: Content) -> some View {
        content.modifier(CardSurface(glow: glow))
    }
}
