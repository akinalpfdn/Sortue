import SwiftUI

struct ModeSelectionView: View {
    let playTransition: Namespace.ID
    var onStartGame: (GameMode) -> Void
    var onSettingsClick: () -> Void
    var onAboutClick: () -> Void
    
    @State private var resumedLevels: [GameMode: Int] = [:]
    @State private var palettePosition: CGFloat = 0
    @State private var selectedMode: GameMode = .casual
    
    @ScaledMetric(relativeTo: .body) private var detailsHeight: CGFloat = 112

    // Rainbow colors for the title gradient
    private let rainbowColors: [Color] = [
        Color(red: 1.0, green: 0.5, blue: 0.5),     // Saturated Pastel Red
        Color(red: 1.0, green: 0.7, blue: 0.28),    // Saturated Pastel Orange
        Color(red: 1.0, green: 0.88, blue: 0.4),    // Saturated Pastel Yellow
        Color(red: 0.47, green: 0.87, blue: 0.47),  // Saturated Pastel Green
        Color(red: 0.47, green: 0.62, blue: 0.8),   // Saturated Pastel Blue
        Color(red: 0.59, green: 0.44, blue: 0.84),  // Saturated Pastel Indigo
        Color(red: 0.76, green: 0.69, blue: 0.88)   // Saturated Pastel Violet
    ]
    
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            AmbientBackground()
            
            VStack(spacing: 0) {
                Text("SORTUE")
                    .font(.app(size: 38).weight(.bold))
                    .tracking(3)
                    .foregroundStyle(LinearGradient(colors: rainbowColors, startPoint: .leading, endPoint: .trailing))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .overlay(alignment: .trailing) { settingsMenu }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                Spacer(minLength: 16)

                WheelPicker(
                    items: GameMode.allCases,
                    initialIndex: GameMode.allCases.firstIndex(of: selectedMode) ?? 0,
                    visibleItemsCount: 3,
                    itemHeight: 50,
                    onScroll: { palettePosition = $0 },
                    onSelectionChanged: { selectedMode = GameMode.allCases[$0] }
                ) { mode, isSelected in
                    Text(mode.name)
                        .font(.app(size: 22).weight(isSelected ? .bold : .medium))
                        .tracking(modeNameTracking)
                        .foregroundColor(isSelected ? .primary : .gray.opacity(0.7))
                }
                .frame(height: 150)

                modeDetails
                    .padding(.top, 16)

                Spacer(minLength: 16)

                playButton
                    // Center the visual weight of the right-pointing triangle.
                    .offset(x: 10)
                    .padding(.bottom, 32)
            }
            .frame(maxWidth: 640)
        }
        .onAppear {
            for mode in [GameMode.precision, .pure] {
                let wins = UserDefaults.standard.integer(forKey: mode.progressKey(dimension: 4))
                let hasBoard = UserDefaults.standard.data(forKey: "savedGameState_\(mode.rawValue)") != nil
                resumedLevels[mode] = wins > 0 || hasBoard ? wins + 1 : nil
            }
        }
    }

    @ViewBuilder private var playButton: some View {
        let button = MosaicPlayButton(action: { onStartGame(selectedMode) }, position: $palettePosition,
                                      levels: resumedLevels, colors: rainbowColors)
        if #available(iOS 18, *) {
            button.matchedTransitionSource(id: MosaicPlayButton.transitionID, in: playTransition)
        } else {
            button
        }
    }

    private var modeDetails: some View {
        let textColor = selectedMode == .pure ? Color(red: 1, green: 0.5, blue: 0.5) : .secondary
        return VStack(spacing: 10) {
            if let level = resumedLevels[selectedMode] {
                Text(String.localizedStringWithFormat(NSLocalizedString("level_number", comment: ""), level))
                    .font(.app(.headline).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }

            VStack(spacing: 6) {
                Text(getModeDescription(selectedMode))
                    .font(.app(.body))
                if selectedMode != .casual {
                    Text("grid_Info")
                        .font(.app(.footnote))
                }
            }
            .foregroundStyle(textColor)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 24)
        .frame(maxWidth: 410)
        .frame(minHeight: detailsHeight, alignment: .top)
    }

    private var settingsMenu: some View {
        Menu {
            Button(action: onSettingsClick) { Label("settings", systemImage: "gearshape") }
            Button(action: onAboutClick) { Label("about", systemImage: "info.circle") }
        } label: {
            let icon = Image(systemName: "gearshape")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
            if #available(iOS 26, *) {
                icon.glassEffect(.regular.interactive(), in: .circle)
            } else {
                icon.background(.thinMaterial, in: Circle())
            }
        }
        .accessibilityLabel(Text("settings"))
    }

    // Letter spacing breaks the joined letters of Arabic and Devanagari, so it is only applied to other scripts.
    private var modeNameTracking: CGFloat {
        ["ar", "hi"].contains(Bundle.main.preferredLocalizations.first) ? 0 : 2
    }
    
    private func getModeDescription(_ mode: GameMode) -> LocalizedStringKey {
        switch mode {
        case .casual: return "casual_Text"
        case .precision: return "ladder_Text"
        case .pure: return "challenge_Text"
        }
    }
}

// MARK: - Mosaic Play Button
struct MosaicPlayButton: View {
    static let transitionID = "home-play"
    let action: () -> Void
    @Binding var position: CGFloat
    let levels: [GameMode: Int]
    let colors: [Color]

    var body: some View {
        let modes = GameMode.allCases
        let start = Int(position)
        let end = (start + 1) % modes.count
        let fraction = Double(position) - Double(start)

        Button(action: action) {
            ZStack {
                ForEach(modes.indices, id: \.self) { index in
                    let mode = modes[index]
                    MosaicGrid(mode: mode, level: levels[mode] ?? 1, colors: colors)
                        // Keep the outgoing mosaic opaque beneath the incoming colors.
                        .opacity(index == start ? 1 : fraction)
                        .zIndex(index == end ? 2 : (index == start ? 1 : 0))
                }
            }
            .frame(width: 80, height: 100)
            .clipShape(TriangleShape())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("start_game"))
        // A play triangle always points right, even in right-to-left languages.
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct TriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height / 2))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct MosaicGrid: View {
    let mode: GameMode
    let level: Int
    let colors: [Color]

    var body: some View {
        let count = mode == .casual ? 5 : GameMode.ladderDimension(at: level)
        let corners = mode.levelSeed(level).map { GameViewModel.generateHarmoniousCorners(seed: $0) }
        Canvas { context, size in
            let width = size.width / CGFloat(count)
            let height = size.height / CGFloat(count)
            var rng = SeededGenerator(seed: 42)
            for row in 0..<count {
                for column in 0..<count {
                    let color = corners.map {
                        RGBData.interpolated(x: column, y: row, width: count, height: count, corners: $0).color
                    } ?? colors.randomElement(using: &rng) ?? .black
                    let rect = CGRect(x: CGFloat(column) * width, y: CGFloat(row) * height,
                                      width: width, height: height)
                    context.fill(Path(rect), with: .color(color))
                    context.stroke(Path(rect), with: .color(.white), lineWidth: 2)
                }
            }
        }
    }
}
