import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

public struct ContentView: View {
    @ObservedObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isReplaceSavedRunAlertPresented: Bool = false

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
        .onAppear {
            appState.reduceMotionEnabled = reduceMotion
            isReplaceSavedRunAlertPresented = (appState.pendingRunStart != nil)
        }
        .onChange(of: reduceMotion) { _, newValue in
            appState.reduceMotionEnabled = newValue
        }
        .onChange(of: appState.pendingRunStart) { _, newValue in
            isReplaceSavedRunAlertPresented = (newValue != nil)
        }
        .onChange(of: isReplaceSavedRunAlertPresented) { _, presented in
            if !presented && appState.pendingRunStart != nil {
                appState.cancelPendingRunStart()
            }
        }
        .alert(
            "Replace Saved Run?",
            isPresented: $isReplaceSavedRunAlertPresented
        ) {
            Button("Start New Run", role: .destructive) {
                appState.confirmPendingRunStart()
            }
            Button("Cancel", role: .cancel) {
                appState.cancelPendingRunStart()
            }
        } message: {
            Text(appState.replaceSavedRunMessage)
        }
    }
}
