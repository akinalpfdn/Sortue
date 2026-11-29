import SwiftUI

struct LevelSelectionView: View {
    let mode: GameMode
    let transition: Namespace.ID
    let onPlay: (Int) -> Void

    @AppStorage private var completed: Int
    @State private var selectedLevel: Int
    @GestureState private var dragDistance: CGFloat = 0
    // Match the 50-point row spacing of the three-mode picker.
    private let levelSpacing: CGFloat = 50
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(mode: GameMode, transition: Namespace.ID, onPlay: @escaping (Int) -> Void) {
        self.mode = mode
        self.transition = transition
        self.onPlay = onPlay
        let key = mode.progressKey(dimension: 4)
        _completed = AppStorage(wrappedValue: 0, key)
        _selectedLevel = State(initialValue: UserDefaults.standard.integer(forKey: key) + 1)
    }

    var body: some View {
        GeometryReader { geometry in
            let side = min(340, geometry.size.width * 0.75, geometry.size.height * 0.49)
            let position = max(1, Double(selectedLevel) + dragDistance / levelSpacing)
            LevelWheel(mode: mode, current: completed + 1, position: position, side: side,
                       transition: transition, reduceMotion: reduceMotion) { level in
                if level != selectedLevel {
                    settle(on: level)
                } else if level <= completed + 1 {
                    onPlay(level)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 8)
                    .updating($dragDistance) { value, distance, _ in
                        distance = value.translation.height
                    }
                    .onEnded { value in
                        let travel = value.translation.height / levelSpacing
                        let projected = value.predictedEndTranslation.height / levelSpacing
                        let momentum = min(1, max(-1, projected - travel))
                        settle(on: selectedLevel + Int((travel + momentum).rounded()))
                    }
            )
            .accessibilityScrollAction { edge in
                switch edge {
                case .top: settle(on: selectedLevel + 1)
                case .bottom: settle(on: selectedLevel - 1)
                default: break
                }
            }
        }
        .clipped()
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(mode.name)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: completed) { _, wins in
            selectedLevel = wins + 1
        }
    }

    private func settle(on level: Int) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.08)) {
            selectedLevel = max(1, level)
        }
    }
}

// Interpolate the wheel position so every card follows the same arc while it settles.
private struct LevelWheel: View, Animatable {
    let mode: GameMode
    let current: Int
    var position: Double
    let side: CGFloat
    let transition: Namespace.ID
    let reduceMotion: Bool
    let onSelect: (Int) -> Void

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let center = max(1, Int(position.rounded()))
        let radius = (side + 72) * 0.65
        ZStack {
            ForEach(max(1, center - 2)...(center + 2), id: \.self) { level in
                let distance = Double(level) - position
                let angle = max(-2, min(2, distance)) * .pi / 3
                let depth = cos(angle)
                let scale = 0.58 + 0.42 * depth
                Button { onSelect(level) } label: {
                    LevelCard(mode: mode, level: level, current: current, side: side, transition: transition)
                }
                .buttonStyle(.plain)
                .disabled(level == center && level > current)
                .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : 23 * sin(angle)),
                                  axis: (x: 1, y: 0, z: 0), perspective: 0.35)
                .scaleEffect(scale)
                .offset(y: -radius * sin(angle))
                .opacity(max(0, min(1, 2 - abs(distance))))
                .zIndex(depth)
                .allowsHitTesting(abs(distance) <= 1.1)
                .accessibilityHidden(level != center)
            }
        }
    }
}

private struct LevelCard: View {
    let mode: GameMode
    let level: Int
    let current: Int
    let side: CGFloat
    let transition: Namespace.ID

    private var dimension: Int { GameMode.ladderDimension(at: level) }
    private var symbol: String {
        if level > current { return "lock.fill" }
        return level == current ? "play.fill" : "checkmark"
    }

    private var stateLabel: LocalizedStringKey {
        if level > current { return "level_locked" }
        return level == current ? "level_current" : "level_completed"
    }

    var body: some View {
        VStack(spacing: 0) {
            transitionSource
                .overlay(alignment: .bottomTrailing) {
                    statusIcon.padding(12)
                }

            HStack(spacing: 8) {
                Text(String.localizedStringWithFormat(NSLocalizedString("level_number", comment: ""), level))
                    .font(.app(.title3).weight(.semibold))
                Spacer(minLength: 0)
                Text(verbatim: "\(dimension) × \(dimension)")
                    .font(.app(.footnote))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: 72)
        }
        .frame(width: side)
        .background(.background)
        .clipShape(.rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.07)) }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(stateLabel))
    }

    @ViewBuilder private var transitionSource: some View {
        let preview = mosaic.frame(width: side, height: side)
        if #available(iOS 18, *) {
            preview.matchedTransitionSource(id: LevelRoute(mode: mode, level: level), in: transition)
        } else {
            preview
        }
    }

    @ViewBuilder private var statusIcon: some View {
        let icon = Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .frame(width: 42, height: 42)
            .accessibilityHidden(true)
        if #available(iOS 26.0, *) {
            icon.glassEffect(.regular, in: .circle)
        } else {
            icon.background(.regularMaterial, in: Circle())
        }
    }

    private var mosaic: some View {
        let corners = level <= current ? GameViewModel.generateHarmoniousCorners(seed: mode.levelSeed(level)) : nil
        let count = dimension
        return Canvas { context, size in
            let step = size.width / CGFloat(count)
            for row in 0..<count {
                for column in 0..<count {
                    let rect = CGRect(x: CGFloat(column) * step, y: CGFloat(row) * step,
                                      width: step, height: step).insetBy(dx: 0.75, dy: 0.75)
                    let color = corners.map {
                        RGBData.interpolated(x: column, y: row, width: count, height: count, corners: $0).color
                    } ?? Color(uiColor: .systemGray5)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
