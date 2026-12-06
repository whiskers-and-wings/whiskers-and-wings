import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

struct GameScreenView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isBoardFocused: Bool

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                hudBar
                BubbleCanvasView(appState: appState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if appState.isPaused && appState.engine.status != .won && appState.engine.status != .lost {
                pauseOverlay
            } else if appState.engine.status == .won {
                winOverlay
            } else if appState.engine.status == .lost {
                lossOverlay
            }
        }
        .focusable()
        .focused($isBoardFocused)
        .focusEffectDisabled()
        .onAppear {
            isBoardFocused = true
        }
        .onKeyPress(.leftArrow) {
            appState.nudgeAim(degrees: 3.5)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            appState.nudgeAim(degrees: -3.5)
            return .handled
        }
        .onKeyPress(.upArrow) {
            appState.fireCurrentBubble()
            return .handled
        }
        .onKeyPress(.return) {
            appState.fireCurrentBubble()
            return .handled
        }
        .onKeyPress(.space) {
            appState.swapBubbles()
            return .handled
        }
        .onKeyPress(.tab) {
            appState.swapBubbles()
            return .handled
        }
        .onKeyPress(.escape) {
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.isPaused.toggle()
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "pP")) { _ in
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.isPaused.toggle()
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "rR")) { _ in
            appState.restartCurrentGame()
            return .handled
        }
    }

    private var hudBar: some View {
        HStack(spacing: 12) {
            Button {
                appState.isPaused = false
                appState.screen = .home
            } label: {
                Image(systemName: "house.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(pillSurface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Home")

            VStack(alignment: .leading, spacing: 2) {
                Text(modeTitle)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                Text(pressureSubtitle)
                    .font(.caption)
                    .foregroundStyle(isPressureUrgent ? Color.orange : .secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("Score")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("\(appState.engine.score)")
                    .font(.headline.monospacedDigit())
            }

            Button {
                appState.isPaused.toggle()
            } label: {
                Image(systemName: appState.isPaused ? "play.fill" : "pause.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(pillSurface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(appState.isPaused ? "Resume" : "Pause")
        }
        .padding(.horizontal, 6)
    }

    private var modeTitle: String {
        switch appState.engine.mode {
        case let .puzzle(stageId):
            let name = appState.engine.stageDefinition?.name ?? ""
            return "Stage \(stageId) · \(name)"
        case .endless:
            return "Endless Arcade"
        }
    }

    private var pressureSubtitle: String {
        switch appState.engine.mode {
        case .puzzle:
            let n = appState.engine.shotsUntilCeilingDrop
            return n == 1 ? "Ceiling drops next shot!" : "Ceiling in \(n) shots"
        case .endless:
            let n = appState.engine.missesUntilRowPush
            return "New row in \(n) misses · Best \(appState.progress.endlessHighScore)"
        }
    }

    private var isPressureUrgent: Bool {
        switch appState.engine.mode {
        case .puzzle: return appState.engine.shotsUntilCeilingDrop <= 1
        case .endless: return appState.engine.missesUntilRowPush <= 1
        }
    }

    private var pauseOverlay: some View {
        modalCard(title: "Paused") {
            VStack(spacing: 10) {
                actionButton("Resume", prominent: true) { appState.isPaused = false }
                actionButton("Restart", prominent: false) { appState.restartCurrentGame() }
                if case .endless = appState.engine.mode {
                    actionButton("New Seed", prominent: false) { appState.rollNewEndlessSeed() }
                }
                actionButton("Home", prominent: false) {
                    appState.isPaused = false
                    appState.screen = .home
                }
            }
        }
    }

    private var winOverlay: some View {
        let stars = appState.engine.starsForCurrentPuzzle()
        return modalCard(title: "Stage Cleared!") {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < stars ? "star.fill" : "star")
                            .font(.title)
                            .foregroundStyle(index < stars ? Color.orange : Color.secondary.opacity(0.35))
                    }
                }
                Text("Score \(appState.engine.score) · \(appState.engine.shotsFired) shots")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                VStack(spacing: 10) {
                    if case let .puzzle(stageId) = appState.engine.mode, stageId < 30 {
                        actionButton("Next Stage", prominent: true) { appState.advanceToNextStage() }
                    }
                    actionButton("Replay Stage", prominent: false) { appState.restartCurrentGame() }
                    actionButton("Worlds & Stages", prominent: false) { appState.screen = .worldSelect }
                }
            }
        }
    }

    private var lossOverlay: some View {
        modalCard(title: "Board Full") {
            VStack(spacing: 14) {
                Text("Score \(appState.engine.score) · Popped \(appState.engine.poppedCount)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                VStack(spacing: 10) {
                    actionButton("Try Again", prominent: true) { appState.restartCurrentGame() }
                    if case .endless = appState.engine.mode {
                        actionButton("New Endless Seed", prominent: false) { appState.rollNewEndlessSeed() }
                    } else {
                        actionButton("Worlds & Stages", prominent: false) { appState.screen = .worldSelect }
                    }
                    actionButton("Home", prominent: false) { appState.screen = .home }
                }
            }
        }
    }

    private func modalCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(title)
                    .font(.title2.bold())
                content()
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(radius: 20)
            .padding(24)
        }
    }

    private func actionButton(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    prominent
                        ? Color(red: 0.14, green: 0.56, blue: 0.96)
                        : (colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(prominent ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private var pillSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.76)
    }
}
