import SwiftUI
struct ContentView: View {
    @StateObject private var rateManager = RateManager.shared
    @State private var appState: AppState = .modeSelection
    @State private var showAbout = false
    @State private var showSettings = false
    
    enum AppState: Equatable {
        case landing
        case modeSelection
        case game(GameMode)
    }

    @State private var path = NavigationPath()
    @Namespace private var playTransition
    @Namespace private var levelTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Rate Popup logic (global overlay)
            if rateManager.showRatePopup && appState != .landing {
                RateOverlay(
                    onRate: rateManager.rateNow,
                    onRemind: rateManager.remindMeLater
                )
                .zIndex(100)
            }
            
            if showAbout {
                AboutOverlay(onDismiss: { withAnimation { showAbout = false } })
                    .zIndex(100)
            }
            
            if showSettings {
                SettingsOverlay(onDismiss: { withAnimation { showSettings = false } })
                    .zIndex(100)
            }
            
            if appState == .landing {
                LandingView(onDismiss: {
                    withAnimation { appState = .modeSelection }
                })
                .transition(.opacity)
                .zIndex(2)
            } else {
                NavigationStack(path: $path) {
                    ModeSelectionView(
                        playTransition: playTransition,
                        onStartGame: { mode in
                            path.append(mode)
                        },
                        onSettingsClick: { withAnimation { showSettings = true } },
                        onAboutClick: { withAnimation { showAbout = true } }
                    )
                    .navigationDestination(for: GameMode.self) { mode in
                        if mode == .casual {
                            GameView(mode: mode, onBack: { path.removeLast() })
                                .navigationBarBackButtonHidden(true)
                        } else {
                            let wheel = LevelSelectionView(mode: mode, transition: levelTransition) { level in
                                path.append(LevelRoute(mode: mode, level: level))
                            }
                            if #available(iOS 18, *), !reduceMotion {
                                wheel.navigationTransition(.zoom(sourceID: MosaicPlayButton.transitionID, in: playTransition))
                            } else {
                                wheel
                            }
                        }
                    }
                    .navigationDestination(for: LevelRoute.self) { route in
                        let game = GameView(mode: route.mode, level: route.level, onBack: { path.removeLast() })
                            .navigationBarBackButtonHidden(true)
                        if #available(iOS 18, *), !reduceMotion {
                            game.navigationTransition(.zoom(sourceID: route, in: levelTransition))
                        } else {
                            game
                        }
                    }
                }
                .zIndex(1)
            }
        }
        .onAppear {
            if rateManager.currentLaunchCount == 0 {
                appState = .landing
            }
        }
    }
}

struct LevelRoute: Hashable {
    let mode: GameMode
    let level: Int
}
