import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct GameScreenView: View {
    private enum PendingDestructiveAction: Equatable {
        case restart
        case leaveToHome
    }

    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isBoardFocused: Bool
    @FocusState private var isModalFocused: Bool
    @State private var pendingAction: PendingDestructiveAction?

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var highlightText: Color {
        BubblePalette.highlightTextColor(dark: colorScheme == .dark, increaseContrast: increaseContrast)
    }

    private var hasModal: Bool {
        appState.isPaused
            || appState.engine.status == .won
            || appState.engine.status == .lost
            || pendingAction != nil
    }

    private var shouldConfirmLeavingRun: Bool {
        (appState.engine.status == .ready || appState.engine.status == .firing)
            && appState.engine.shotsFired >= 1
    }

    private func requestRestart() {
        if shouldConfirmLeavingRun {
            appState.cancelAimDrag()
            pendingAction = .restart
        } else {
            appState.restartCurrentGame()
        }
    }

    private func requestLeaveHome() {
        if shouldConfirmLeavingRun {
            appState.cancelAimDrag()
            pendingAction = .leaveToHome
        } else {
            appState.isPaused = false
            appState.screen = .home
        }
    }

    var body: some View {
        GeometryReader { geo in
            let isWideTabletop = geo.size.width >= 760 && geo.size.width > geo.size.height
            ZStack {
                if isWideTabletop {
                    HStack(spacing: 16) {
                        leftTabletopWing
                            .frame(width: min(250, max(205, geo.size.width * 0.23)))

                        VStack(spacing: 6) {
                            hudBar
                            BubbleCanvasView(appState: appState)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .overlay(alignment: .top) {
                                    if let tip = appState.activeMechanicTip {
                                        mechanicTipBanner(tip: tip)
                                            .padding(.top, 6)
                                    }
                                }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        rightTabletopWing
                            .frame(width: min(250, max(205, geo.size.width * 0.23)))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .disabled(hasModal)
                    .accessibilityHidden(hasModal)
                } else {
                    VStack(spacing: 6) {
                        hudBar
                        if let stage = appState.engine.stageDefinition {
                            starEfficiencyBar(stage: stage)
                        }
                        BubbleCanvasView(appState: appState)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(alignment: .top) {
                                if let tip = appState.activeMechanicTip {
                                    mechanicTipBanner(tip: tip)
                                        .padding(.top, 6)
                                }
                            }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .disabled(hasModal)
                    .accessibilityHidden(hasModal)
                }

                if let toastAnimal = appState.unlockToastAnimal, !hasModal {
                    VStack {
                        sanctuaryUnlockToast(animal: toastAnimal)
                            .padding(.top, 56)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .transaction { if reduceMotion { $0.animation = nil } }
                }

                if appState.isPaused && appState.engine.status != .won && appState.engine.status != .lost {
                    pauseOverlay
                } else if appState.engine.status == .won {
                    winOverlay
                } else if appState.engine.status == .lost {
                    lossOverlay
                }
            }
        }
        .focusable()
        .focused($isBoardFocused)
        .focusEffectDisabled()
        .onAppear {
            isBoardFocused = !hasModal
            isModalFocused = hasModal
        }
        .onChange(of: hasModal) { _, modalOpen in
            if modalOpen {
                appState.cancelAimDrag()
            }
            isBoardFocused = !modalOpen
            isModalFocused = modalOpen
        }
        .alert(
            pendingAction == .restart ? "Restart Run?" : "Leave Game?",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            )
        ) {
            Button(pendingAction == .restart ? "Restart" : "Leave", role: .destructive) {
                let action = pendingAction
                pendingAction = nil
                switch action {
                case .restart:
                    appState.restartCurrentGame()
                case .leaveToHome:
                    appState.isPaused = false
                    appState.screen = .home
                case nil:
                    break
                }
            }
            Button("Cancel", role: .cancel) {
                pendingAction = nil
            }
        } message: {
            Text(
                pendingAction == .restart
                    ? "Your current progress in this stage will be reset."
                    : "Return to Home? Your current in-progress run will not be saved."
            )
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
            if appState.engine.status == .won {
                if case let .puzzle(stageId) = appState.engine.mode, stageId < 30 {
                    appState.advanceToNextStage()
                } else {
                    appState.restartCurrentGame()
                }
                return .handled
            }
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
            if pendingAction != nil {
                pendingAction = nil
                return .handled
            }
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.togglePause()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "pP")) { _ in
            guard pendingAction == nil else { return .ignored }
            if appState.engine.status == .ready || appState.engine.status == .firing {
                appState.togglePause()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "rR")) { _ in
            guard !hasModal else { return .ignored }
            requestRestart()
            return .handled
        }
    }

    private var hudBar: some View {
        HStack(spacing: 10) {
            Button {
                requestLeaveHome()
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                Text(pressureSubtitle)
                    .font(.caption)
                    .foregroundStyle(isPressureUrgent ? highlightText : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
                appState.togglePause()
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
        let accent = BubblePalette.worldTextAccent(for: stage.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)

        return HStack(spacing: 10) {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { idx in
                    Image(systemName: idx < projected ? "star.fill" : "star")
                        .font(.caption2)
                        .foregroundStyle(idx < projected ? highlightText : Color.secondary.opacity(0.45))
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                    Capsule()
                        .fill(projected == 3 ? highlightText : (projected == 2 ? accent : Color.secondary))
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
            switch appState.engine.stageObjective {
            case .clearAll:
                let n = appState.engine.shotsUntilCeilingDrop
                return n == 1 ? "Ceiling drops next shot!" : "Ceiling in \(n) shots"
            case let .rescueLanterns(coords):
                let freed = coords.count - appState.engine.remainingLanternCoords.count
                let n = appState.engine.shotsUntilCeilingDrop
                return "Lanterns \(freed)/\(coords.count) · Ceiling in \(n)"
            case let .shotLimit(maxShots):
                let left = max(0, maxShots - appState.engine.shotsFired)
                return "Zen · \(left) shot\(left == 1 ? "" : "s") left"
            }
        case .endless:
            let n = appState.engine.missesUntilRowPush
            return "New row in \(n) misses · Best \(appState.progress.endlessHighScore)"
        }
    }

    private var isPressureUrgent: Bool {
        switch appState.engine.mode {
        case .puzzle, .daily:
            if let budget = appState.engine.remainingShotBudget {
                return budget <= 3
            }
            return appState.engine.shotsUntilCeilingDrop <= 1
        case .endless: return appState.engine.missesUntilRowPush <= 1
        }
    }

    // MARK: - Wide-Screen Tabletop Side Wings (macOS & Landscape iPad)

    private var leftTabletopWing: some View {
        let companion = appState.activeCompanion
        let accent = BubblePalette.worldAccent(for: companion.world)
        let textAccent = BubblePalette.worldTextAccent(for: companion.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let nextVisitor = appState.progress.nextUnlockCandidate(unlockAll: appState.preferences.unlockAllStages)

        return ScrollView {
            VStack(spacing: 14) {
                // Companion Specimen Card
                VStack(spacing: 10) {
                    Button {
                        appState.pokeCompanion()
                    } label: {
                        AnimalPortraitView(animal: companion, mood: appState.companionMood, size: 96)
                            .overlay(Circle().stroke(accent, lineWidth: 2.4))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(companion.name) the \(companion.species)")
                    .accessibilityHint("Activate to hear \(companion.name)'s call")

                VStack(spacing: 2) {
                    Text(companion.name)
                        .font(.system(.title3, design: .serif, weight: .bold))
                    Text(companion.species)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(textAccent)
                    Text(companion.latinName)
                        .font(.caption2.italic())
                        .foregroundStyle(.secondary)
                }

                Text("\"\(companion.quip)\"")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if appState.preferences.companionPerksEnabled {
                    Text("\(companion.trait.title) · \(companion.trait.shortBadge)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(textAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.14), in: Capsule())
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(noteSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(increaseContrast ? 0.72 : 0.28), lineWidth: increaseContrast ? 1.5 : 1))

            // Live Sanctuary Unlock Quest Tracker
            if let nextVisitor {
                let prog = nextVisitor.unlockGoal.progress(for: appState.progress)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("SANCTUARY QUEST")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(textAccent)
                        Spacer()
                        Text("\(prog.current)/\(prog.target)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(nextVisitor.unlockGoal.description)
                        .font(.caption.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    ProgressView(value: Double(prog.current), total: Double(max(1, prog.target)))
                        .tint(textAccent)
                    Text("Invites a new \(nextVisitor.world.animalSingularName.lowercased()) visitor")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(noteSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var rightTabletopWing: some View {
        let accent = BubblePalette.worldAccent(for: appState.engine.worldTheme)
        let textAccent = BubblePalette.worldTextAccent(for: appState.engine.worldTheme, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return ScrollView {
            VStack(spacing: 14) {
            // Stage Objective & Par Efficiency Card
            VStack(alignment: .leading, spacing: 10) {
                Text("STAGE GOAL")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(textAccent)
                Text(appState.engine.objectiveSummary)
                    .font(.system(.headline, design: .serif, weight: .bold))
                if let stage = appState.engine.stageDefinition {
                    starEfficiencyBar(stage: stage)
                        .padding(.horizontal, -12)
                }
                Divider()
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Combo")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(appState.engine.comboCount)x")
                            .font(.headline.monospacedDigit())
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Bank Shots")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(appState.engine.bankShotCount)")
                            .font(.headline.monospacedDigit())
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(noteSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(increaseContrast ? 0.72 : 0.28), lineWidth: increaseContrast ? 1.5 : 1))

            // Quiet Tabletop Controls Card
            VStack(alignment: .leading, spacing: 6) {
                Text("CONTROLS")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Text("Drag or ←/→ to aim (Shift for 1° fine aim)")
                Text("Release or Return to shoot · Space to swap")
                Text("F for Fireball · P pause · R restart")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(noteSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .scrollIndicators(.hidden)
    }

    private func mechanicTipBanner(tip: MechanicTip) -> some View {
        let accent = BubblePalette.worldAccent(for: appState.engine.worldTheme)
        let textAccent = BubblePalette.worldTextAccent(for: appState.engine.worldTheme, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return HStack(spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.subheadline)
                .foregroundStyle(highlightText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tip.title)
                    .font(.caption.weight(.bold))
                Text(tip.body)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button {
                appState.dismissMechanicTip()
            } label: {
                Text("Got it")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(accent.opacity(0.16), in: Capsule())
                    .foregroundStyle(textAccent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(floatingBannerSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.78 : 0.42), lineWidth: increaseContrast ? 1.5 : 1)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.38 : 0.16), radius: 8, y: 3)
        .padding(.horizontal, 10)
    }

    private var pauseOverlay: some View {
        let world = appState.engine.worldTheme
        let companion = appState.activeCompanion
        let discoveredInWorld = AnimalFactCatalog.facts(in: world).first {
            appState.progress.isFactUnlocked(stageId: $0.stageId, unlockAll: appState.preferences.unlockAllStages)
        }

        let bodyContent = VStack(spacing: 12) {
            HStack(spacing: 12) {
                AnimalPortraitView(animal: companion, mood: .idle, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(companion.name) · \(world.title)")
                        .font(.subheadline.weight(.bold))
                    if let note = discoveredInWorld {
                        Text(note.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Clear a stage to unlock a naturalist field note!")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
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

        return modalCard(title: "Paused") {
            ViewThatFits(in: .vertical) {
                bodyContent
                ScrollView {
                    bodyContent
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
                                .foregroundStyle(index < stars ? highlightText : Color.secondary.opacity(0.45))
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
                            .foregroundStyle(highlightText)
                    }

                    if !appState.lastUnlockedAnimals.isEmpty {
                        ForEach(appState.lastUnlockedAnimals) { unlockedAnimal in
                            sanctuaryVisitorCard(animal: unlockedAnimal)
                        }
                    } else if let nextGoal = appState.progress.nextUnlockCandidate(unlockAll: appState.preferences.unlockAllStages) {
                        nextVisitorGoalCard(animal: nextGoal)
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

    private func sanctuaryUnlockToast(animal: SanctuaryAnimal) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return HStack(spacing: 10) {
            AnimalPortraitView(animal: animal, mood: .victory, size: 38)
                .overlay(Circle().stroke(accent, lineWidth: 1.6))
            VStack(alignment: .leading, spacing: 1) {
                Text("SANCTUARY VISITOR ARRIVED!")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(textAccent)
                Text("\(animal.name) the \(animal.species)")
                    .font(.subheadline.weight(.bold))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(accent.opacity(increaseContrast ? 0.80 : 0.50), lineWidth: increaseContrast ? 1.6 : 1.2))
        .shadow(radius: 8)
    }

    private func sanctuaryVisitorCard(animal: SanctuaryAnimal) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        return HStack(spacing: 12) {
            AnimalPortraitView(animal: animal, mood: .victory, size: 52)
                .overlay(Circle().stroke(highlightText, lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text("NEW SANCTUARY VISITOR!")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(highlightText)
                Text("\(animal.name) · \(animal.species)")
                    .font(.subheadline.weight(.bold))
                Text("Trait: \(animal.trait.title) (\(animal.trait.shortBadge))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.78 : 0.45), lineWidth: increaseContrast ? 1.6 : 1.2)
        )
    }

    private func nextVisitorGoalCard(animal: SanctuaryAnimal) -> some View {
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let prog = animal.unlockGoal.progress(for: appState.progress)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NEXT SANCTUARY VISITOR")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(textAccent)
                Spacer()
                Text("\(prog.current)/\(prog.target)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(animal.unlockGoal.description)
                .font(.caption)
                .foregroundStyle(.primary)
            ProgressView(value: Double(prog.current), total: Double(max(1, prog.target)))
                .tint(textAccent)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func factSpecimenCard(fact: AnimalFact) -> some View {
        let accent = BubblePalette.worldAccent(for: fact.world)
        let textAccent = BubblePalette.worldTextAccent(for: fact.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CompanionPortraitView(world: fact.world, mood: .victory, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FIELD NOTE DISCOVERED")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(textAccent)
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
                .stroke(accent.opacity(increaseContrast ? 0.72 : 0.35), lineWidth: increaseContrast ? 1.5 : 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var lossOverlay: some View {
        let outOfShots = appState.engine.remainingShotBudget == 0 && !appState.engine.grid.hasReachedDangerLine()
        let bodyContent = VStack(spacing: 14) {
            AnimalPortraitView(animal: appState.activeCompanion, mood: .danger, size: 64)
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

        return modalCard(title: outOfShots ? "Out of Shots" : "Board Full") {
            ViewThatFits(in: .vertical) {
                bodyContent
                ScrollView {
                    bodyContent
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
            .focusable()
            .focused($isModalFocused)
            .focusEffectDisabled()
        }
    }

    private func actionButton(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        let buttonFill = BubblePalette.worldButtonFill(for: appState.engine.worldTheme, increaseContrast: increaseContrast)
        return Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(
                    prominent
                        ? buttonFill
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

    private var floatingBannerSurface: Color {
        colorScheme == .dark
            ? Color(red: 0.12, green: 0.14, blue: 0.15).opacity(0.96)
            : Color(red: 0.99, green: 0.97, blue: 0.92).opacity(0.97)
    }
}
