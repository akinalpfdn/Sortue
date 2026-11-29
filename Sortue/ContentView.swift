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
                            LevelSelectionView(mode: mode) { level in
                                path.append(LevelRoute(mode: mode, level: level))
                            }
                        }
                    }
                    .navigationDestination(for: LevelRoute.self) { route in
                        GameView(mode: route.mode, level: route.level, onBack: { path.removeLast() })
                            .navigationBarBackButtonHidden(true)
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

private struct LevelRoute: Hashable {
    let mode: GameMode
    let level: Int
}
