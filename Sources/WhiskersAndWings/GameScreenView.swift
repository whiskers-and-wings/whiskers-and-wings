import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct GameScreenView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isBoardFocused: Bool

    private var hasModal: Bool {
        appState.isPaused || appState.engine.status == .won || appState.engine.status == .lost
    }

    var body: some View {
        ZStack {
            VStack(spacing: 6) {
                hudBar
                if let stage = appState.engine.stageDefinition {
                    starEfficiencyBar(stage: stage)
                }
                BubbleCanvasView(appState: appState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .disabled(hasModal)
            .accessibilityHidden(hasModal)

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
            isBoardFocused = !hasModal
        }
        .onChange(of: hasModal) { _, modalOpen in
            isBoardFocused = !modalOpen
        }
        .onKeyPress(keys: [.leftArrow]) { press in
            guard !hasModal else { return .ignored }
            let step = press.modifiers.contains(.shift) ? 1.0 : 3.5
            appState.nudgeAim(degrees: step)
            return .handled
        }
        .onKeyPress(keys: [.rightArrow]) { press in
            guard !hasModal else { return .ignored }
            let step = press.modifiers.contains(.shift) ? -1.0 : -3.5
            appState.nudgeAim(degrees: step)
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard !hasModal else { return .ignored }
            appState.fireCurrentBubble()
            return .handled
        }
        .onKeyPress(.return) {
            guard !hasModal else { return .ignored }
            appState.fireCurrentBubble()
            return .handled
        }
        .onKeyPress(.space) {
            guard !hasModal else { return .ignored }
            appState.swapBubbles()
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "fF")) { _ in
            guard !hasModal else { return .ignored }
            appState.activateFireball()
            return .handled
        }
        .onKeyPress(.escape) {
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.isPaused.toggle()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "pP")) { _ in
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.isPaused.toggle()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "rR")) { _ in
            guard !hasModal else { return .ignored }
            appState.restartCurrentGame()
            return .handled
        }
    }

    private var hudBar: some View {
        HStack(spacing: 10) {
            Button {
                appState.isPaused = false
                appState.screen = .home
            } label: {
                Image(systemName: "house.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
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
            .accessibilityElement(children: .combine)

            Button {
                appState.isPaused.toggle()
            } label: {
                Image(systemName: appState.isPaused ? "play.fill" : "pause.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(pillSurface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(appState.isPaused ? "Resume" : "Pause")
        }
        .padding(.horizontal, 6)
    }

    /// Live 3-Star Efficiency Gauge (#11) showing shot efficiency vs stage par.
    private func starEfficiencyBar(stage: StageDefinition) -> some View {
        let projected = appState.engine.projectedStarsForPuzzle()
        let shots = appState.engine.shotsFired
        let maxGaugeShots = max(1, stage.parShots + 8)
        let remainingFraction = max(0.08, min(1.0, 1.0 - Double(shots) / Double(maxGaugeShots)))
        let accent = BubblePalette.worldAccent(for: stage.world)

        return HStack(spacing: 10) {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { idx in
                    Image(systemName: idx < projected ? "star.fill" : "star")
                        .font(.caption2)
                        .foregroundStyle(idx < projected ? Color.orange : Color.secondary.opacity(0.35))
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                    Capsule()
                        .fill(projected == 3 ? Color.orange : (projected == 2 ? accent : Color.secondary))
                        .frame(width: geo.size.width * remainingFraction)
                }
            }
            .frame(height: 6)

            Text("Par \(shots)/\(stage.parShots)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Efficiency: \(projected) stars projected, \(shots) of \(stage.parShots) par shots")
    }

    private var modeTitle: String {
        switch appState.engine.mode {
        case let .puzzle(stageId):
            let name = appState.engine.stageDefinition?.name ?? ""
            return "Stage \(stageId) · \(name)"
        case .endless:
            return "Endless Arcade"
        case let .daily(dateKey, _):
            return "Daily · \(dateKey)"
        }
    }

    private var pressureSubtitle: String {
        switch appState.engine.mode {
        case .puzzle, .daily:
            let n = appState.engine.shotsUntilCeilingDrop
            return n == 1 ? "Ceiling drops next shot!" : "Ceiling in \(n) shots"
        case .endless:
            let n = appState.engine.missesUntilRowPush
            return "New row in \(n) misses · Best \(appState.progress.endlessHighScore)"
        }
    }

    private var isPressureUrgent: Bool {
        switch appState.engine.mode {
        case .puzzle, .daily: return appState.engine.shotsUntilCeilingDrop <= 1
        case .endless: return appState.engine.missesUntilRowPush <= 1
        }
    }

    private var pauseOverlay: some View {
        let world = appState.engine.worldTheme
        let discoveredInWorld = AnimalFactCatalog.facts(in: world).first {
            appState.progress.isFactUnlocked(stageId: $0.stageId, unlockAll: appState.preferences.unlockAllStages)
        }

        return modalCard(title: "Paused") {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    CompanionPortraitView(world: world, mood: .idle, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(world.companionName) · \(world.title)")
                            .font(.subheadline.weight(.bold))
                        if let note = discoveredInWorld {
                            Text(note.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        } else {
                            Text("Clear a stage to unlock a naturalist field note!")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(noteSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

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
    }

    private var winOverlay: some View {
        let stars = appState.engine.starsForCurrentPuzzle()
        let isDaily: Bool
        if case .daily = appState.engine.mode { isDaily = true } else { isDaily = false }
        let unlockedFact = appState.lastUnlockedFact ?? fallbackFactForCurrentMode()

        return modalCard(title: isDaily ? "Daily Cleared!" : "Stage Cleared!") {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: index < stars ? "star.fill" : "star")
                                .font(.title)
                                .foregroundStyle(index < stars ? Color.orange : Color.secondary.opacity(0.35))
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(stars) out of 3 stars")

                    Text("Score \(appState.engine.score) · \(appState.engine.shotsFired) shots")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if isDaily {
                        let streak = appState.progress.activeDailyStreak(asOf: DailyChallenge.todayDateKey())
                        Text("Daily Streak: \(streak) day\(streak == 1 ? "" : "s")")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.orange)
                    }

                    if let fact = unlockedFact {
                        factSpecimenCard(fact: fact)
                    }

                    VStack(spacing: 10) {
                        let hasNextStage: Bool = {
                            if case let .puzzle(stageId) = appState.engine.mode, stageId < 30 {
                                return true
                            }
                            return false
                        }()
                        if hasNextStage {
                            actionButton("Next Stage", prominent: true) { appState.advanceToNextStage() }
                        }
                        actionButton(isDaily ? "Replay Daily" : "Replay Stage", prominent: !hasNextStage) {
                            appState.restartCurrentGame()
                        }
                        actionButton("Field Guide", prominent: false) {
                            appState.selectedWorld = unlockedFact?.world ?? appState.engine.worldTheme
                            appState.screen = .fieldGuide
                        }
                        actionButton(isDaily ? "Home" : "Worlds & Stages", prominent: false) {
                            appState.screen = isDaily ? .home : .worldSelect
                        }
                    }
                }
            }
            .frame(maxHeight: 370)
        }
    }

    private func fallbackFactForCurrentMode() -> AnimalFact? {
        switch appState.engine.mode {
        case let .puzzle(stageId):
            return AnimalFactCatalog.fact(forStageId: stageId)
        case let .daily(dateKey, _):
            return AnimalFactCatalog.dailyFact(forDateKey: dateKey)
        case .endless:
            return nil
        }
    }

    private func factSpecimenCard(fact: AnimalFact) -> some View {
        let accent = BubblePalette.worldAccent(for: fact.world)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CompanionPortraitView(world: fact.world, mood: .victory, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FIELD NOTE DISCOVERED")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                    Text(fact.title)
                        .font(.subheadline.weight(.bold))
                    Text("\(fact.world.animalSingularName) · \(fact.latinName)")
                        .font(.caption2.italic())
                        .foregroundStyle(.secondary)
                }
            }
            Text(fact.body)
                .font(.caption)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(0.35), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var lossOverlay: some View {
        modalCard(title: "Board Full") {
            VStack(spacing: 14) {
                CompanionPortraitView(world: appState.engine.worldTheme, mood: .danger, size: 64)
                Text("Score \(appState.engine.score) · Popped \(appState.engine.poppedCount)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                VStack(spacing: 10) {
                    actionButton("Try Again", prominent: true) { appState.restartCurrentGame() }
                    if case .endless = appState.engine.mode {
                        actionButton("New Endless Seed", prominent: false) { appState.rollNewEndlessSeed() }
                    } else if case .puzzle = appState.engine.mode {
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
            VStack(spacing: 14) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                content()
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(radius: 20)
            .padding(20)
        }
    }

    private func actionButton(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        let accent = BubblePalette.worldAccent(for: appState.engine.worldTheme)
        return Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    prominent
                        ? accent
                        : (colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(prominent ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private var pillSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.80)
    }

    private var noteSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : Color(red: 0.98, green: 0.95, blue: 0.88).opacity(0.92)
    }
}
