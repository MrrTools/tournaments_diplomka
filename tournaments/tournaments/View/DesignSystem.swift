//
//  DesignSystem.swift
//  tournaments
//
//  Shared colors, fonts and building blocks of the app's look.
//

import SwiftUI

enum Theme {
    static let accent = Color.purple
    static let background = Color.black
    static let surface = Color(white: 0.10)
    static let raised = Color(white: 0.18)
    static let line = Color.white.opacity(0.12)
    static let muted = Color.white.opacity(0.68)
}

extension Font {
    /// Heavy condensed face for titles, names in the spotlight and scores.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.condensed)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 52)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 48)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}

// MARK: - Building blocks

extension View {
    func card(padding: CGFloat = 20) -> some View {
        self
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    /// Text field look used in all forms.
    func fieldStyle() -> some View {
        self
            .textFieldStyle(.plain)
            .font(.body)
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Horizontal row of choices. Scrolls when the choices do not fit.
struct ChipBar<Value: Hashable>: View {
    let items: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.value) { item in
                        let selected = item.value == selection
                        Button(item.title) { selection = item.value }
                            .buttonStyle(.plain)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(selected ? Theme.accent : Theme.raised, in: Capsule())
                            .contentShape(Capsule())
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .id(item.value)
                    }
                }
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, value in
                withAnimation { proxy.scrollTo(value, anchor: .center) }
            }
        }
    }
}

struct PlayerAvatar: View {
    let name: String
    let photoData: Data?
    var size: CGFloat = 36

    var body: some View {
        Group {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(name.prefix(1).uppercased())
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Theme.accent.opacity(0.45))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Two panes next to each other on iPad, one at a time where space is narrow.
struct TwoPane<Leading: View, Trailing: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selected = 0
    let leadingTitle: String
    let trailingTitle: String
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        if horizontalSizeClass == .regular {
            HStack(alignment: .top, spacing: 20) {
                pane(leadingTitle) { leading }
                pane(trailingTitle) { trailing }
            }
        } else {
            VStack(spacing: 14) {
                ChipBar(items: [(0, leadingTitle), (1, trailingTitle)], selection: $selected)
                if selected == 0 { leading.card(padding: 14) } else { trailing.card(padding: 14) }
            }
        }
    }

    private func pane<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.title2.bold())
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }
}

struct SegmentedProgress: View {
    let played: Int
    let total: Int

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.raised)
                Capsule().fill(Theme.accent)
                    .frame(width: total > 0 ? geometry.size.width * CGFloat(min(played, total)) / CGFloat(total) : 0)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// The two lines that join a pair of players and lead to the next round.
struct PairConnector: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let middle = rect.width * 0.55
        path.move(to: CGPoint(x: 0, y: rect.minY))
        path.addLine(to: CGPoint(x: middle, y: rect.minY))
        path.addLine(to: CGPoint(x: middle, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        path.move(to: CGPoint(x: middle, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// Sheet with a title, a close button and the app's black background.
struct SheetScaffold<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(24)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Sport and format names

enum Labels {
    static func sportIcon(_ sport: String) -> String {
        switch sport {
        case "Football": return "soccerball"
        case "Hockey": return "hockey.puck.fill"
        case "Tennis": return "tennisball.fill"
        case "Racing": return "flag.checkered"
        default: return "trophy.fill"
        }
    }

    static func formatName(_ type: String) -> String {
        type == "Group Stage and KO" ? "Groups and Knockout" : type
    }

    static func formatDescription(_ type: String) -> String {
        switch type {
        case "Group Stage and KO": return "Groups first, the best advance to the bracket."
        case "Single Elimination": return "One loss and you are out. The fastest format."
        case "Double Elimination": return "Each pair plays two matches, the total decides."
        case "Loser Bracket": return "You are out only after a second loss."
        case "Round Robin": return "Everyone plays everyone, the table decides."
        case "Playoff": return "Best of 3, 5 or 7 in every round."
        case "Championship": return "Points for the finish in every race."
        default: return ""
        }
    }

    static func formatIcon(_ type: String) -> String {
        switch type {
        case "Group Stage and KO": return "rectangle.3.group.fill"
        case "Single Elimination": return "trophy.fill"
        case "Double Elimination": return "arrow.left.arrow.right"
        case "Loser Bracket": return "arrow.uturn.up"
        case "Round Robin": return "tablecells.fill"
        case "Playoff": return "square.stack.3d.up.fill"
        case "Championship": return "list.number"
        default: return "trophy.fill"
        }
    }
}
