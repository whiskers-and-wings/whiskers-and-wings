import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct GameScreenView: View {
    private enum PendingDestructiveAction: Equatable {
        case restart
        case newEndlessSeed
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

    private func requestNewEndlessSeed() {
        if shouldConfirmLeavingRun {
            appState.cancelAimDrag()
            pendingAction = .newEndlessSeed
        } else {
            appState.rollNewEndlessSeed()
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
        .onChange(of: pendingAction) { _, newValue in
            appState.isConfirmingAction = (newValue != nil)
        }
        .onDisappear {
            appState.isConfirmingAction = false
        }
        .alert(
            pendingActionTitle,
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            )
        ) {
            Button(pendingActionConfirmLabel, role: .destructive) {
                let action = pendingAction
                pendingAction = nil
                switch action {
                case .restart:
                    appState.restartCurrentGame()
                case .newEndlessSeed:
                    appState.rollNewEndlessSeed()
                case .leaveToHome:
                    appState.abandonRunToHome()
                case nil:
                    break
                }
            }
            Button("Cancel", role: .cancel) {
                pendingAction = nil
            }
        } message: {
            Text(pendingActionMessage)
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
            if pendingAction != nil { return .ignored }
            if appState.isPaused && appState.engine.status != .won && appState.engine.status != .lost {
                appState.isPaused = false
                return .handled
            }
            if appState.engine.status == .won {
                if case let .puzzle(stageId) = appState.engine.mode {
                    if stageId < 30 {
                        appState.advanceToNextStage()
                    } else {
                        appState.screen = .sanctuary
                    }
                } else {
                    appState.restartCurrentGame()
                }
                return .handled
            }
            if appState.engine.status == .lost {
                appState.restartCurrentGame()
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
            if appState.engine.equippedBooster != nil {
                appState.cancelBooster()
            } else if appState.engine.superBeamAvailable {
                appState.equipSuperBeam()
            } else if appState.engine.beamReady {
                appState.equipBeam()
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "bB")) { _ in
            guard !hasModal else { return .ignored }
            if appState.engine.equippedBooster == .beam {
                appState.cancelBooster()
            } else if appState.engine.beamReady {
                appState.equipBeam()
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "sS")) { _ in
            guard !hasModal else { return .ignored }
            if appState.engine.equippedBooster == .superBeam {
                appState.cancelBooster()
            } else if appState.engine.superBeamAvailable {
                appState.equipSuperBeam()
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "cC")) { _ in
            guard !hasModal, appState.engine.equippedBooster != nil else { return .ignored }
            appState.cancelBooster()
            return .handled
        }
        .onKeyPress(.escape) {
            if pendingAction != nil {
                pendingAction = nil
                return .handled
            }
            if appState.engine.equippedBooster != nil && !appState.isPaused && appState.engine.status == .ready {
                appState.cancelBooster()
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

    private var pendingActionTitle: String {
        switch pendingAction {
        case .restart: return "Restart Run?"
        case .newEndlessSeed: return "Roll New Seed?"
        case .leaveToHome, nil: return "Leave Game?"
        }
    }

    private var pendingActionConfirmLabel: String {
        switch pendingAction {
        case .restart: return "Restart"
        case .newEndlessSeed: return "New Seed"
        case .leaveToHome, nil: return "Leave"
        }
    }

    private var pendingActionMessage: String {
        let willResetStreak: Bool = {
            guard appState.progress.stageWinStreak > 0 else { return false }
            switch appState.engine.mode {
            case .puzzle, .daily: return true
            case .endless: return false
            }
        }()
        let streakNote = willResetStreak
            ? " This will also reset your \(appState.progress.stageWinStreak)-win streak."
            : ""
        switch pendingAction {
        case .restart:
            return "Your current progress in this stage will be reset.\(streakNote)"
        case .newEndlessSeed:
            return "Start a fresh Endless board with a new seed? Your current run will end."
        case .leaveToHome, nil:
            return "Return to Home and discard your in-progress run?\(streakNote)"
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
            .buttonStyle(SanctuaryInteractiveButtonStyle(pressedScale: 0.94))
            .accessibilityLabel("Home")

            VStack(alignment: .leading, spacing: 2) {
                Text(modeTitle)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text(pressureSubtitle)
                    .font(.caption)
                    .foregroundStyle(isPressureUrgent ? highlightText : .secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.80)
            }

            Spacer(minLength: 4)

            if appState.progress.stageWinStreak >= 1 {
                let streak = appState.progress.stageWinStreak
                let superReady = streak >= GameEngine.superBeamStreakThreshold
                Label("Streak \(streak)", systemImage: "flame.fill")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(
                        superReady
                            ? (colorScheme == .dark ? BubblePalette.superBeamGold : Color(red: 0.60, green: 0.30, blue: 0.00))
                            : highlightText
                    )
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        (superReady ? BubblePalette.superBeamGold : highlightText).opacity(colorScheme == .dark ? 0.22 : 0.14),
                        in: Capsule()
                    )
                    .accessibilityLabel("Win streak \(streak)\(superReady ? ", Super Beam unlocked" : "")")
            }

            if appState.engine.comboCount >= 2 {
                Text("\(appState.engine.comboCount)x")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(highlightText)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(highlightText.opacity(colorScheme == .dark ? 0.22 : 0.14), in: Capsule())
                    .accessibilityLabel("\(appState.engine.comboCount) combo streak")
            }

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
            .buttonStyle(SanctuaryInteractiveButtonStyle(pressedScale: 0.94))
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
        let nextVisitor = appState.progress.nextUnlockCandidate(unlockAll: appState.preferences.unlockAllStages, asOf: appState.todayKey)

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

                if let runTrait = appState.engine.companionTrait {
                    Text("\(runTrait.title) · \(runTrait.shortBadge)")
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
                let prog = nextVisitor.unlockGoal.progress(for: appState.progress, asOf: appState.todayKey)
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
                Text("B Beam · S Super Beam · C/Esc cancel")
                Text("F smart Beam toggle · P pause · R restart")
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
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let nextVisitor = appState.progress.nextUnlockCandidate(unlockAll: appState.preferences.unlockAllStages, asOf: appState.todayKey)

        let infoContent = VStack(spacing: 10) {
            HStack(spacing: 12) {
                AnimalPortraitView(animal: companion, mood: .idle, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(companion.name) · \(world.title)")
                        .font(.subheadline.weight(.bold))
                    Text(
                        appState.engine.companionTrait.map { "\($0.title) · \($0.shortBadge)" }
                            ?? "Classic Rules active"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(textAccent)
                    Text("Goal: \(appState.engine.objectiveSummary)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(noteSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let nextVisitor {
                nextVisitorGoalCard(animal: nextVisitor)
            }
        }

        return modalCard(title: "Paused") {
            VStack(spacing: 12) {
                ViewThatFits(in: .vertical) {
                    infoContent
                    ScrollView {
                        infoContent
                    }
                    .frame(maxHeight: 220)
                }

                VStack(spacing: 10) {
                    actionButton("Resume", prominent: true) { appState.isPaused = false }
                    actionButton("Restart", prominent: false) { requestRestart() }
                    if case .endless = appState.engine.mode {
                        actionButton("New Seed", prominent: false) { requestNewEndlessSeed() }
                    }
                    actionButton("Home", prominent: false) { requestLeaveHome() }
                }
            }
        }
    }

    private var winOverlay: some View {
        let stars = appState.engine.starsForCurrentPuzzle()
        let isDaily: Bool
        let puzzleStageId: Int?
        switch appState.engine.mode {
        case let .puzzle(id):
            isDaily = false
            puzzleStageId = id
        case .daily:
            isDaily = true
            puzzleStageId = nil
        case .endless:
            isDaily = false
            puzzleStageId = nil
        }
        let isGrandFinale = puzzleStageId == 30
        let nextSanctuaryWorld: WorldTheme? = {
            switch puzzleStageId {
            case 10: return .sunlitCatLoft
            case 20: return .songbirdCanopy
            default: return nil
            }
        }()
        let modalTitle: String = {
            if isDaily { return "Daily Cleared!" }
            if isGrandFinale { return "Grand Sanctuary Complete!" }
            if puzzleStageId == 10 { return "Red Panda Grove Cleared!" }
            if puzzleStageId == 20 { return "Sunlit Cat Loft Cleared!" }
            return "Stage Cleared!"
        }()
        let unlockedFact = appState.lastUnlockedFact ?? fallbackFactForCurrentMode()
        let hasNextStage = (puzzleStageId ?? 30) < 30 && !isDaily

        let detailsContent = VStack(spacing: 12) {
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

            if appState.progress.stageWinStreak >= 1 {
                let streak = appState.progress.stageWinStreak
                let superReady = streak >= GameEngine.superBeamStreakThreshold
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                    Text("Streak \(streak)\(superReady ? " · Super Beam Next Stage!" : "")")
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(highlightText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(highlightText.opacity(colorScheme == .dark ? 0.20 : 0.12), in: Capsule())
            }

            if isDaily {
                let streak = appState.progress.activeDailyStreak(asOf: appState.todayKey)
                Text("Daily Streak: \(streak) day\(streak == 1 ? "" : "s")")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(highlightText)
            }

            if let arrivingWorld = nextSanctuaryWorld {
                sanctuaryArrivalCard(world: arrivingWorld)
            } else if isGrandFinale {
                grandFinaleCard
            }

            if !appState.lastUnlockedAnimals.isEmpty {
                ForEach(appState.lastUnlockedAnimals) { unlockedAnimal in
                    sanctuaryVisitorCard(animal: unlockedAnimal)
                }
            } else if let nextGoal = appState.progress.nextUnlockCandidate(unlockAll: appState.preferences.unlockAllStages, asOf: appState.todayKey) {
                nextVisitorGoalCard(animal: nextGoal)
            }

            if let fact = unlockedFact {
                factSpecimenCard(fact: fact)
            }
        }

        return modalCard(title: modalTitle) {
            VStack(spacing: 14) {
                ScrollView {
                    detailsContent
                }
                .frame(maxHeight: 290)

                // Action buttons stay pinned below the scroll region so the primary CTA is always reachable
                VStack(spacing: 10) {
                    if let arrivingWorld = nextSanctuaryWorld {
                        actionButton("Enter \(arrivingWorld.title)", prominent: true) {
                            appState.advanceToNextStage()
                        }
                    } else if hasNextStage {
                        actionButton("Next Stage", prominent: true) { appState.advanceToNextStage() }
                    } else if isGrandFinale {
                        actionButton("Visit My Sanctuary", prominent: true) {
                            appState.screen = .sanctuary
                        }
                    }

                    actionButton(isDaily ? "Replay Daily" : "Replay Stage", prominent: !hasNextStage && !isGrandFinale) {
                        appState.restartCurrentGame()
                    }

                    HStack(spacing: 10) {
                        actionButton("Field Guide", prominent: false) {
                            appState.selectedWorld = unlockedFact?.world ?? appState.engine.worldTheme
                            appState.screen = .fieldGuide
                        }
                        actionButton(isDaily ? "Home" : "Worlds", prominent: false) {
                            appState.screen = isDaily ? .home : .worldSelect
                        }
                    }
                }
            }
        }
    }

    private func sanctuaryArrivalCard(world: WorldTheme) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return HStack(spacing: 12) {
            CompanionPortraitView(world: world, mood: .victory, size: 54)
                .overlay(Circle().stroke(accent, lineWidth: 2))
            VStack(alignment: .leading, spacing: 3) {
                Text("New Sanctuary Unlocked")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(textAccent)
                Text("Welcome to \(world.title)")
                    .font(.system(.subheadline, design: .serif, weight: .bold))
                Text("\(world.companionName) the \(world.companionSpecies) awaits you ahead.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.78 : 0.48), lineWidth: increaseContrast ? 1.6 : 1.2)
        )
    }

    private var grandFinaleCard: some View {
        let visitors = SanctuaryCatalog.animals.filter {
            appState.progress.isAnimalUnlocked($0.id, unlockAll: appState.preferences.unlockAllStages)
        }.count
        return VStack(alignment: .leading, spacing: 4) {
            Text("All Three Sanctuaries Mastered")
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(highlightText)
            Text("\(appState.progress.totalStars)/90 Stars · \(visitors)/\(SanctuaryCatalog.animals.count) Sanctuary Visitors welcomed across Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(highlightText.opacity(0.45), lineWidth: 1.2)
        )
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
        let prog = animal.unlockGoal.progress(for: appState.progress, asOf: appState.todayKey)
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
        let outOfShots = appState.engine.remainingShotBudget == 0 && !appState.engine.hasReachedDangerLine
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
        .buttonStyle(SanctuaryInteractiveButtonStyle())
        .onKeyPress(.return) {
            action()
            return .handled
        }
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
