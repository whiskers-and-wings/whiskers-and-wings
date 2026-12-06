import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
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
                colors: BubblePalette.worldBackdropColors(for: appState.activeWorldTheme, dark: colorScheme == .dark),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            switch appState.screen {
            case .home:
                HomeView(appState: appState)
            case .sanctuary:
                SanctuaryView(appState: appState)
            case .worldSelect:
                WorldSelectView(appState: appState)
            case .fieldGuide:
                FieldGuideView(appState: appState)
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
}
