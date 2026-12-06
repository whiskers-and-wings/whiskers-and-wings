import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

public struct ContentView: View {
    @ObservedObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: BubblePalette.worldBackdropColors(for: activeWorld, dark: colorScheme == .dark),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            switch appState.screen {
            case .home:
                HomeView(appState: appState)
            case .worldSelect:
                WorldSelectView(appState: appState)
            case .playing:
                GameScreenView(appState: appState)
            case .settings:
                SettingsView(appState: appState)
            }
        }
        #if os(macOS)
        .frame(minWidth: 340, minHeight: 540)
        #endif
    }

    private var activeWorld: WorldTheme {
        switch appState.screen {
        case .playing:
            return appState.engine.worldTheme
        case .worldSelect:
            return appState.selectedWorld
        case .home, .settings:
            return StageCatalog.stage(id: appState.progress.highestUnlockedStage)?.world ?? .coastalGlass
        }
    }
}
