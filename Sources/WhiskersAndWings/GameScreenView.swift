import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct GameScreenView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isBoardFocused: Bool
    @FocusState private var isModalFocused: Bool

    private var hasModal: Bool {
        appState.isPaused || appState.engine.status == .won || appState.engine.status == .lost
    }

    var body: some View {
        GeometryReader { geo in
            let isWideTabletop = geo.size.width >= 760
            ZStack {
                if isWideTabletop {
                    HStack(spacing: 16) {
                        leftTabletopWing
                            .frame(width: min(250, max(205, geo.size.width * 0.23)))

                        VStack(spacing: 6) {
                            hudBar
                            if let tip = appState.activeMechanicTip {
                                mechanicTipBanner(tip: tip)
                            }
                            BubbleCanvasView(appState: appState)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                        if let tip = appState.activeMechanicTip {
                            mechanicTipBanner(tip: tip)
                        }
                        BubbleCanvasView(appState: appState)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            isBoardFocused = !modalOpen
            isModalFocused = modalOpen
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
                        .foregroundStyle(accent)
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
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.14), in: Capsule())
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(noteSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(0.28), lineWidth: 1))

            // Live Sanctuary Unlock Quest Tracker
            if let nextVisitor {
                let prog = nextVisitor.unlockGoal.progress(for: appState.progress)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("SANCTUARY QUEST")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accent)
                        Spacer()
                        Text("\(prog.current)/\(prog.target)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(nextVisitor.unlockGoal.description)
                        .font(.caption.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    ProgressView(value: Double(prog.current), total: Double(max(1, prog.target)))
                        .tint(accent)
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
        return ScrollView {
            VStack(spacing: 14) {
            // Stage Objective & Par Efficiency Card
            VStack(alignment: .leading, spacing: 10) {
                Text("STAGE GOAL")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accent)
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
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(accent.opacity(0.28), lineWidth: 1))

            // Quiet Tabletop Controls Card
            VStack(alignment: .leading, spacing: 6) {
                Text("CONTROLS")
                    .font(.system(size: 10, weight: .bold))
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
        return HStack(spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.subheadline)
                .foregroundStyle(Color.orange)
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
                    .foregroundStyle(accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal, 6)
    }

    private var pauseOverlay: some View {
        let world = appState.engine.worldTheme
        let companion = appState.activeCompanion
        let discoveredInWorld = AnimalFactCatalog.facts(in: world).first {
            appState.progress.isFactUnlocked(stageId: $0.stageId, unlockAll: appState.preferences.unlockAllStages)
        }

        return modalCard(title: "Paused") {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    AnimalPortraitView(animal: companion, mood: .idle, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(companion.name) · \(world.title)")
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
        return HStack(spacing: 10) {
            AnimalPortraitView(animal: animal, mood: .victory, size: 38)
                .overlay(Circle().stroke(accent, lineWidth: 1.6))
            VStack(alignment: .leading, spacing: 1) {
                Text("SANCTUARY VISITOR ARRIVED!")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accent)
                Text("\(animal.name) the \(animal.species)")
                    .font(.subheadline.weight(.bold))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(accent.opacity(0.5), lineWidth: 1.2))
        .shadow(radius: 8)
    }

    private func sanctuaryVisitorCard(animal: SanctuaryAnimal) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        return HStack(spacing: 12) {
            AnimalPortraitView(animal: animal, mood: .victory, size: 52)
                .overlay(Circle().stroke(Color.orange, lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text("NEW SANCTUARY VISITOR!")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.orange)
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
                .stroke(accent.opacity(0.45), lineWidth: 1.2)
        )
    }

    private func nextVisitorGoalCard(animal: SanctuaryAnimal) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let prog = animal.unlockGoal.progress(for: appState.progress)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NEXT SANCTUARY VISITOR")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                Spacer()
                Text("\(prog.current)/\(prog.target)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(animal.unlockGoal.description)
                .font(.caption)
                .foregroundStyle(.primary)
            ProgressView(value: Double(prog.current), total: Double(max(1, prog.target)))
                .tint(accent)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        let outOfShots = appState.engine.remainingShotBudget == 0 && !appState.engine.grid.hasReachedDangerLine()
        return modalCard(title: outOfShots ? "Out of Shots" : "Board Full") {
            VStack(spacing: 14) {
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
