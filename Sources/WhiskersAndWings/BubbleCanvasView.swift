import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-inspired tactile playfield with living botanical backdrops, animated animal companion
/// (Rusty / Mochi / Pip), 5 floor scoring buckets, Bubble-charged Column Beam & Win-Streak Super Beam, and Apple Accessibility.
struct BubbleCanvasView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @GestureState private var isGestureDragging: Bool = false
    @State private var dragStartBoardPoint: Point2D?
    @State private var dragStartedOnLauncher: Bool = false
    @State private var dragMovedOffLauncher: Bool = false

    private var effectiveSymbolMode: ColorblindSymbolMode {
        if differentiateWithoutColor && appState.preferences.colorblindMode != .highContrast {
            return .highContrast
        }
        return appState.preferences.colorblindMode
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var isTimelinePaused: Bool {
        if appState.isPaused || appState.isConfirmingAction {
            return true
        }
        let hasEffects = appState.isSimulatingEffects || appState.hasActiveVisualEffects
        switch appState.engine.status {
        case .won, .lost:
            return !hasEffects
        case .ready:
            return reduceMotion && !hasEffects && !appState.isAimingDrag
        case .firing:
            return false
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = resolvedBoardLayout(containerSize: proxy.size)
            let customBackdrop = ArtAssets.image(named: appState.engine.worldTheme.backdropAssetName)

            ZStack {
                // Optional custom Wingspan habitat PNG subtly tinted inside the playfield frame
                if let customBackdrop {
                    customBackdrop
                        .resizable()
                        .scaledToFill()
                        .frame(width: layout.boardRect.width, height: layout.boardRect.height)
                        .opacity(colorScheme == .dark ? 0.24 : 0.30)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .position(x: layout.boardRect.midX, y: layout.boardRect.midY)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                TimelineView(.animation(paused: isTimelinePaused)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in
                        drawScene(in: &context, size: size, layout: layout, time: time)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isGestureDragging) { _, state, _ in
                                state = true
                            }
                            .onChanged { value in
                                let boardPt = layout.toBoardPoint(value.location)
                                if appState.engine.status == .won && !appState.showWinOverlay {
                                    appState.skipWinFinale()
                                    return
                                }
                                if dragStartBoardPoint == nil {
                                    dragStartBoardPoint = boardPt
                                    let distFromLauncher = hypot(boardPt.x - HexGrid.launcherOrigin.x, boardPt.y - HexGrid.launcherOrigin.y)
                                    dragStartedOnLauncher = distFromLauncher <= HexGrid.bubbleRadius * 1.95
                                    dragMovedOffLauncher = false
                                    appState.skipOpeningPan()
                                }
                                if dragStartedOnLauncher && !dragMovedOffLauncher {
                                    let start = dragStartBoardPoint ?? boardPt
                                    let moved = hypot(boardPt.x - start.x, boardPt.y - start.y)
                                    if moved >= HexGrid.bubbleRadius * 0.9 || (HexGrid.launcherOrigin.y - boardPt.y) >= HexGrid.bubbleRadius * 1.1 {
                                        dragMovedOffLauncher = true
                                    } else {
                                        return
                                    }
                                }
                                appState.updateAim(boardPoint: boardPt, isDragging: true)
                            }
                            .onEnded { value in
                                let boardPt = layout.toBoardPoint(value.location)
                                let wasLauncherTap = dragStartedOnLauncher && !dragMovedOffLauncher
                                dragStartBoardPoint = nil
                                dragStartedOnLauncher = false
                                dragMovedOffLauncher = false
                                if appState.engine.status == .won && !appState.showWinOverlay {
                                    appState.skipWinFinale()
                                    return
                                }
                                if wasLauncherTap {
                                    appState.cancelAimDrag()
                                    appState.swapBubbles()
                                } else {
                                    appState.endAimDrag(boardPoint: boardPt)
                                }
                            }
                    )
                    .onChange(of: isGestureDragging) { _, active in
                        if !active && (appState.isAimingDrag || appState.isDragCancelled) {
                            appState.cancelAimDrag()
                        }
                    }
                    #if os(macOS)
                    .onContinuousHover { phase in
                        if case let .active(location) = phase, !appState.isAimingDrag {
                            let boardPt = layout.toBoardPoint(location)
                            appState.updateAim(boardPoint: boardPt, isDragging: false)
                        }
                    }
                    #endif
                    .onChange(of: timeline.date) { _, newDate in
                        appState.tick(now: newDate)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(playfieldAccessibilityLabel)
                .accessibilityValue(playfieldAccessibilityValue)
                .accessibilityHint("Swipe up to aim right, swipe down to aim left. Double-tap to fire.")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment:
                        appState.nudgeAim(degrees: -5.0)
                    case .decrement:
                        appState.nudgeAim(degrees: 5.0)
                    @unknown default:
                        break
                    }
                }
                .accessibilityAction {
                    appState.fireCurrentBubble()
                }
                .accessibilityAction(named: Text("Fire bubble")) {
                    appState.fireCurrentBubble()
                }
                .accessibilityAction(named: Text("Swap bubble")) {
                    appState.swapBubbles()
                }
                .accessibilityAction(named: Text("Equip Column Beam")) {
                    appState.equipBeam()
                }
                .accessibilityAction(named: Text("Equip Super Beam")) {
                    appState.equipSuperBeam()
                }
                .accessibilityAction(named: Text("Cancel Beam")) {
                    appState.cancelBooster()
                }

                // Hoisted outside TimelineView so interactive SwiftUI controls don't rebuild at 60Hz (#8)
                // Companion perched beside the launcher; unified 4-slot Booster Dock lives below the board.
                companionOverlay(layout: layout)
                swapOverlay(layout: layout)

                if appState.engine.status == .ready || appState.engine.status == .firing {
                    boosterDockOverlay(layout: layout)
                }
            }
            .onAppear {
                appState.reduceMotionEnabled = reduceMotion
            }
            .onChange(of: reduceMotion) { _, newValue in
                appState.reduceMotionEnabled = newValue
            }
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.68), value: appState.engine.beamReady)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.68), value: appState.engine.superBeamAvailable)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.75), value: appState.engine.equippedBooster)
        }
    }

    private var playfieldAccessibilityLabel: String {
        let world = appState.engine.worldTheme
        let comp = appState.activeCompanion
        return "Whiskers and Wings playfield in \(world.title) with \(comp.name) the \(comp.species)"
    }

    private var aimAccessibilityDescription: String {
        let deg = Int((appState.engine.aimAngleRadians * 180.0 / .pi).rounded())
        let offset = 90 - deg // negative = left, 0 = straight up, positive = right
        if offset == 0 {
            return "Aim straight up"
        } else if offset < 0 {
            let n = abs(offset)
            return "Aim \(n) \(n == 1 ? "degree" : "degrees") left"
        } else {
            return "Aim \(offset) \(offset == 1 ? "degree" : "degrees") right"
        }
    }

    private var playfieldAccessibilityValue: String {
        let engine = appState.engine
        let remaining = engine.grid.cells.count
        let current = engine.currentBubble.accessibilityName
        let next = engine.nextBubble.accessibilityName
        var parts: [String] = []
        if let booster = engine.equippedBooster {
            parts.append(booster == .superBeam ? "Super Beam equipped" : "Column Beam equipped")
            parts.append(aimAccessibilityDescription)
            if let guide = appState.cachedAimGuide() {
                let n = guide.predictedBeamCoords.count
                parts.append("targeting \(n) \(n == 1 ? "bubble" : "bubbles")")
            }
        } else {
            parts.append("Current bubble \(current)")
            parts.append("next \(next)")
            parts.append(aimAccessibilityDescription)
            if let guide = appState.cachedAimGuide() {
                let snapVisible = guide.predictedSnapCoord.map {
                    engine.grid.isRowVisible($0.row, cameraTopRow: engine.cameraTopRow)
                } ?? false
                let hasVisibleMatch = !guide.predictedMatchCoords.isEmpty && (
                    snapVisible || guide.predictedMatchCoords.contains {
                        engine.grid.isRowVisible($0.row, cameraTopRow: engine.cameraTopRow)
                    }
                )
                if hasVisibleMatch {
                    let matchTotal = guide.predictedMatchCoords.count + 1
                    let targetsLantern = !guide.predictedMatchCoords.isDisjoint(with: engine.remainingLanternCoords)
                    parts.append(targetsLantern ? "predicts \(matchTotal)-bubble match freeing a lantern" : "predicts \(matchTotal)-bubble match")
                } else if let snap = guide.predictedSnapCoord,
                          !engine.grid.isRowVisible(snap.row, cameraTopRow: engine.cameraTopRow) {
                    parts.append("lands above the visible rows")
                }
            }
        }
        parts.append("\(remaining) bubbles on board")
        let hiddenRows = Int(engine.cameraTopRow.rounded())
        if hiddenRows > 0 {
            parts.append("\(hiddenRows) hidden \(hiddenRows == 1 ? "row" : "rows") above")
        }
        switch engine.mode {
        case .puzzle, .daily:
            if let budget = engine.remainingShotBudget {
                parts.append("\(budget) shots left")
            }
            if engine.ceilingDropInterval != nil {
                parts.append("ceiling drops in \(engine.shotsUntilCeilingDrop) shots")
            }
        case .endless:
            parts.append("new row in \(engine.missesUntilRowPush) misses")
        }
        if engine.isInDangerZone {
            parts.append("danger zone active")
        }
        return parts.joined(separator: ", ")
    }

    private func companionScreenPos(layout: BoardLayout) -> CGPoint {
        let base = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x - 9.0, y: HexGrid.launcherOrigin.y - 0.15)
        )
        return CGPoint(
            x: max(layout.boardRect.minX + 24, base.x),
            y: base.y
        )
    }

    private func beamScreenPos(layout: BoardLayout) -> CGPoint {
        let comp = companionScreenPos(layout: layout)
        let base = layout.toScreenPoint(AppState.beamMeterBoardPoint)
        let minSeparation: CGFloat = 48
        if hypot(base.x - comp.x, base.y - comp.y) < minSeparation {
            return CGPoint(x: max(base.x, comp.x + minSeparation), y: comp.y - 18)
        }
        return base
    }

    private func swapButtonScreenPos(layout: BoardLayout) -> CGPoint {
        let groupCenter = swapScreenPos(layout: layout)
        let bubbleSize = min(max(26, layout.scale * 1.95), 42)
        let showDoublePeek = appState.engine.companionTrait == .doublePeek && appState.engine.upcomingBubble != nil
        guard showDoublePeek else { return groupCenter }
        let swapWidth = max(44, bubbleSize + 6)
        let thenWidth = max(24, bubbleSize * 0.58)
        let totalWidth = swapWidth + 4 + thenWidth
        let swapCenterX = groupCenter.x - totalWidth * 0.5 + swapWidth * 0.5
        return CGPoint(x: swapCenterX, y: groupCenter.y)
    }

    func resolvedBoardLayout(containerSize: CGSize) -> BoardLayout {
        BoardLayout(containerSize: containerSize, bottomReserve: 64)
    }

    private func boosterDockOverlay(layout: BoardLayout) -> some View {
        let engine = appState.engine
        let armed = engine.equippedBooster
        let dockY = layout.boardRect.maxY + layout.bottomReserve * 0.5
        let dockWidth = min(layout.boardRect.width, 390)

        return ZStack {
            if let equipped = armed, engine.status == .ready {
                let isSuper = equipped == .superBeam
                let ringColor: Color = {
                    switch equipped {
                    case .superBeam: return BubblePalette.superBeamGold
                    case .bomb: return Color.orange
                    case .rainbow: return Color.purple
                    case .rowLightning: return Color.cyan
                    case .beam: return BubblePalette.beamCyan
                    }
                }()
                Button {
                    appState.cancelBooster()
                } label: {
                    Label("Cancel \(isSuper ? "Super Beam" : equipped.rawValue.capitalized)", systemImage: "xmark.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(minWidth: 120, minHeight: 44)
                        .background(Color.black.opacity(colorScheme == .dark ? 0.90 : 0.86), in: Capsule())
                        .overlay(Capsule().stroke(ringColor, lineWidth: increaseContrast ? 2.4 : 1.8))
                        .shadow(color: .black.opacity(0.24), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel \(isSuper ? "Super Beam" : equipped.rawValue)")
                .accessibilityHint("Unequips booster without spending inventory or charge")
                .transition(.scale(scale: 0.88).combined(with: .opacity))
            } else {
                HStack(spacing: 8) {
                    dockSlotButton(
                        kind: .bomb,
                        icon: "flame.fill",
                        tint: Color.orange,
                        chargeFraction: Double(engine.dropBombCharge) / Double(max(1, engine.dropBombThreshold)),
                        freeReady: engine.freeBombReady,
                        count: appState.progress.boosterInventory.bomb,
                        comboBadge: nil,
                        isSuper: false
                    )
                    dockSlotButton(
                        kind: .rainbow,
                        icon: "rainbow",
                        tint: Color.purple,
                        chargeFraction: 0,
                        freeReady: false,
                        count: appState.progress.boosterInventory.rainbow,
                        comboBadge: nil,
                        isSuper: false
                    )
                    dockSlotButton(
                        kind: .rowLightning,
                        icon: "bolt.horizontal.fill",
                        tint: Color.cyan,
                        chargeFraction: 0,
                        freeReady: false,
                        count: appState.progress.boosterInventory.rowLightning,
                        comboBadge: nil,
                        isSuper: false
                    )
                    dockSlotButton(
                        kind: .beam,
                        icon: engine.superBeamAvailable ? "sparkles" : "arrow.up.circle.fill",
                        tint: engine.superBeamAvailable ? BubblePalette.superBeamGold : BubblePalette.beamCyan,
                        chargeFraction: max(
                            Double(engine.popStreakCharge) / Double(max(1, engine.beamStreakThreshold)),
                            Double(engine.beamCharge) / Double(max(1, engine.beamChargeThreshold))
                        ),
                        freeReady: engine.beamReady || engine.superBeamAvailable,
                        count: appState.progress.boosterInventory.beam,
                        comboBadge: engine.popStreakCharge >= 2 ? "x\(engine.popStreakCharge)" : nil,
                        isSuper: engine.superBeamAvailable
                    )
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(width: dockWidth)
                .background(
                    (colorScheme == .dark ? Color(red: 0.10, green: 0.13, blue: 0.13) : Color(red: 0.96, green: 0.93, blue: 0.87)).opacity(0.95),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12), lineWidth: 1.2)
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(height: 56)
        .position(x: layout.boardRect.midX, y: dockY)
    }

    private func dockSlotButton(
        kind: TrayBoosterKind,
        icon: String,
        tint: Color,
        chargeFraction: Double,
        freeReady: Bool,
        count: Int,
        comboBadge: String?,
        isSuper: Bool
    ) -> some View {
        let clampedCharge = min(1.0, max(0.0, chargeFraction))
        let available = freeReady || count > 0
        let dark = colorScheme == .dark

        return Button {
            if isSuper {
                appState.equipSuperBeam()
            } else {
                appState.equipTrayBooster(kind)
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    .overlay(alignment: .bottom) {
                        if clampedCharge > 0 {
                            GeometryReader { g in
                                Rectangle()
                                    .fill(tint.opacity(freeReady ? 0.42 : 0.28))
                                    .frame(height: g.size.height * CGFloat(clampedCharge))
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                freeReady ? tint : (dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12)),
                                lineWidth: freeReady ? 2.2 : 1.0
                            )
                    )
                    .overlay {
                        VStack(spacing: 1) {
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(available ? tint : .secondary)
                            Text(isSuper ? "Super" : kind.displayName)
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(available ? .primary : .secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }

                if freeReady {
                    Text(isSuper ? "★" : "FREE")
                        .font(.system(size: 7.5, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(tint, in: Capsule())
                        .offset(x: 4, y: -4)
                } else {
                    Text("\(count)")
                        .font(.system(size: 9, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(count > 0 ? .white : .secondary)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(count > 0 ? tint.opacity(0.92) : Color.gray.opacity(0.45), in: Circle())
                        .offset(x: 3, y: -3)
                }
            }
            .overlay(alignment: .topLeading) {
                if let comboBadge {
                    Text(comboBadge)
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.green.opacity(0.88), in: Capsule())
                        .offset(x: -3, y: -6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 46)
            .opacity(available ? 1.0 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!available || appState.engine.status != .ready)
        .accessibilityLabel("\(isSuper ? "Super Beam" : kind.displayName) booster, \(freeReady ? "free charge ready" : "\(count) remaining")")
    }

    private func needsStackedSuperBeam(layout: BoardLayout) -> Bool {
        let swapButtonPos = swapButtonScreenPos(layout: layout)
        let launcherPos = layout.toScreenPoint(HexGrid.launcherOrigin)
        return launcherPos.x + 48 > swapButtonPos.x - 52
    }

    private func superBeamScreenPos(layout: BoardLayout) -> CGPoint {
        let swapButtonPos = swapButtonScreenPos(layout: layout)
        let launcherPos = layout.toScreenPoint(HexGrid.launcherOrigin)
        let base = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x + 4.15, y: HexGrid.launcherOrigin.y - 0.15)
        )
        if layout.bottomReserve > 0 {
            let stackedX = min(layout.boardRect.maxX - 34, max(launcherPos.x + 48, swapButtonPos.x))
            return CGPoint(x: stackedX, y: layout.boardRect.maxY + layout.bottomReserve * 0.5)
        }
        let maxX = swapButtonPos.x - 52
        let minX = launcherPos.x + 48
        if minX <= maxX {
            let preferredX = (launcherPos.x + swapButtonPos.x) * 0.5
            let clampedX = min(maxX, max(minX, preferredX))
            let minY = layout.toScreenY(HexGrid.dangerLineY) + 24
            return CGPoint(x: clampedX, y: max(minY, base.y))
        }
        // Fallback if called without a reserved bottom strip.
        let stackedX = min(layout.boardRect.maxX - 34, max(launcherPos.x + 48, swapButtonPos.x))
        return CGPoint(x: stackedX, y: swapButtonPos.y - 52)
    }

    private func swapScreenPos(layout: BoardLayout) -> CGPoint {
        let bubbleSize = min(max(26, layout.scale * 1.95), 42)
        let showDoublePeek = appState.engine.companionTrait == .doublePeek && appState.engine.upcomingBubble != nil
        let rawCenter = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x + (showDoublePeek ? 8.4 : 7.8), y: HexGrid.launcherOrigin.y - 0.15)
        )
        let swapWidth = max(44, bubbleSize + 6)
        let thenWidth = max(24, bubbleSize * 0.58)
        let totalWidth: CGFloat = showDoublePeek ? (swapWidth + 4 + thenWidth) : swapWidth
        let clampedX = min(layout.boardRect.maxX - totalWidth * 0.5 - 4, rawCenter.x)
        return CGPoint(x: clampedX, y: rawCenter.y)
    }

    private func companionOverlay(layout: BoardLayout) -> some View {
        let pos = companionScreenPos(layout: layout)
        let avatarSize = min(max(36, layout.scale * 2.65), 56)
        let companion = appState.activeCompanion
        let mood = appState.companionMood
        let ringColor: Color = {
            switch mood {
            case .celebrate, .victory: return Color.orange
            case .danger: return Color.red
            case .swap: return BubblePalette.worldAccent(for: companion.world)
            case .idle, .aiming: return BubblePalette.worldAccent(for: companion.world).opacity(0.75)
            }
        }()
        let emoteBadge: String? = {
            switch mood {
            case .celebrate: return "✨"
            case .victory: return "★"
            case .swap: return "♪"
            case .danger: return "!"
            case .idle, .aiming: return nil
            }
        }()
        let scale: CGFloat = (!reduceMotion && (mood == .celebrate || mood == .victory)) ? 1.12 : 1.0
        let aimTiltDeg: Double = reduceMotion ? 0 : ((appState.engine.aimAngleRadians - .pi * 0.5) * -9.0)
        let hopY: CGFloat = (!reduceMotion && (mood == .celebrate || mood == .victory)) ? -4.0 : 0.0

        return Button {
            appState.pokeCompanion()
        } label: {
            ZStack(alignment: .topTrailing) {
                if let custom = ArtAssets.image(named: companion.assetName) {
                    custom
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.24)
                        .frame(width: avatarSize, height: avatarSize)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(ringColor, lineWidth: mood == .idle || mood == .aiming ? 2.0 : 2.8)
                        )
                        .shadow(color: ringColor.opacity(0.28), radius: mood == .celebrate ? 6 : 2, y: 2)
                        .rotationEffect(.degrees(aimTiltDeg))
                        .offset(y: hopY)
                        .scaleEffect(scale)
                        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55), value: mood)
                        .accessibilityHidden(true)
                } else {
                    Color.clear
                        .frame(width: max(44, avatarSize), height: max(44, avatarSize))
                }

                if let emoteBadge, ArtAssets.image(named: companion.assetName) != nil {
                    Text(emoteBadge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(ringColor, in: Capsule())
                        .offset(x: 4, y: -4)
                        .accessibilityHidden(true)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .position(pos)
        .accessibilityLabel("\(companion.name) the \(companion.species)")
        .accessibilityHint("Tap to hear \(companion.name)'s call")
    }

    private func beamOverlay(layout: BoardLayout) -> some View {
        let pos = beamScreenPos(layout: layout)
        let size = min(max(26, layout.scale * 1.85), 38)
        let engine = appState.engine
        let ready = engine.beamReady && engine.status == .ready
        let equipped = engine.equippedBooster == .beam
        let progressFrac = min(1.0, Double(engine.beamCharge) / Double(max(1, engine.beamChargeThreshold)))
        let pulseScale: CGFloat = (!reduceMotion && appState.isBeamReadyPulsing) ? 1.12 : 1.0

        return Group {
            if ready {
                Button {
                    appState.equipBeam()
                } label: {
                    VStack(spacing: 2) {
                        ZStack {
                            Circle()
                                .fill(BubblePalette.beamCyan.opacity(equipped ? 0.42 : 0.25))
                                .frame(width: size + 8, height: size + 8)
                            Circle()
                                .stroke(
                                    equipped ? Color.white : BubblePalette.beamCyan,
                                    lineWidth: equipped ? 2.6 : 2.0
                                )
                                .frame(width: size + 6, height: size + 6)
                            Image(systemName: "arrow.up")
                                .font(.system(size: size * 0.48, weight: .black))
                                .foregroundStyle(colorScheme == .dark ? Color.white : Color(red: 0.04, green: 0.34, blue: 0.52))
                        }
                        Text("Beam")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(colorScheme == .dark ? BubblePalette.beamCyan : Color(red: 0.04, green: 0.36, blue: 0.56))
                            .lineLimit(1)
                    }
                    .scaleEffect(pulseScale)
                    .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.65), value: appState.isBeamReadyPulsing)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Equip Column Beam")
                .accessibilityHint("Equips a straight piercing laser column through the bubble stack")
            } else {
                VStack(spacing: 2) {
                    ZStack {
                        Circle()
                            .stroke(
                                colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.14),
                                lineWidth: 3.0
                            )
                            .frame(width: size, height: size)
                        Circle()
                            .trim(from: 0, to: progressFrac)
                            .stroke(
                                BubblePalette.beamCyan,
                                style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: size, height: size)
                        Text("\(engine.beamCharge)/\(engine.beamChargeThreshold)")
                            .font(.system(size: max(9, size * 0.28), weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                    }
                    Text("Beam")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(minWidth: 44, minHeight: 44)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Column Beam charge: \(engine.beamCharge) of \(engine.beamChargeThreshold) bubbles")
            }
        }
        .position(pos)
    }

    private func superBeamOverlay(layout: BoardLayout) -> some View {
        let pos = superBeamScreenPos(layout: layout)
        let size = min(max(26, layout.scale * 1.85), 38)
        let equipped = appState.engine.equippedBooster == .superBeam

        return Button {
            appState.equipSuperBeam()
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    BubblePalette.superBeamGold.opacity(equipped ? 0.55 : 0.35),
                                    BubblePalette.beamCyan.opacity(equipped ? 0.45 : 0.26),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: size + 8, height: size + 8)
                    Circle()
                        .stroke(
                            equipped ? Color.white : BubblePalette.superBeamGold,
                            lineWidth: equipped ? 2.8 : 2.0
                        )
                        .frame(width: size + 6, height: size + 6)
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? BubblePalette.superBeamGold : Color(red: 0.58, green: 0.30, blue: 0.02))
                }
                Text("Super Beam")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(
                        BubblePalette.highlightTextColor(
                            dark: colorScheme == .dark,
                            increaseContrast: increaseContrast
                        )
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .position(pos)
        .accessibilityLabel("Equip Super Beam")
        .accessibilityHint("Equips a wide golden-cyan win-streak laser beam")
    }

    private func cancelBoosterOverlay(layout: BoardLayout) -> some View {
        // Sits cleanly along the bottom basket center bar (like Bubble Pop!) with zero overlap on boosters or playable rows
        let rawPos = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x, y: HexGrid.bucketTopY + 0.80)
        )
        let pos = CGPoint(x: rawPos.x, y: min(layout.boardRect.maxY - 22, rawPos.y))
        let isSuper = appState.engine.equippedBooster == .superBeam
        let ringColor = isSuper ? BubblePalette.superBeamGold : BubblePalette.beamCyan

        return Button {
            appState.cancelBooster()
        } label: {
            Label("Cancel", systemImage: "xmark.circle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Color.black.opacity(colorScheme == .dark ? 0.92 : 0.88),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .stroke(ringColor, lineWidth: increaseContrast ? 2.4 : 1.8)
                )
                .shadow(color: .black.opacity(0.28), radius: 6, y: 2)
                .frame(minWidth: 64, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(pos)
        .accessibilityLabel("Cancel \(isSuper ? "Super Beam" : "Column Beam")")
        .accessibilityHint("Unequips the active beam without spending charge or streak")
    }

    private func swapOverlay(layout: BoardLayout) -> some View {
        let bubbleSize = min(max(26, layout.scale * 1.95), 42)
        let canSwap = appState.engine.status == .ready && appState.engine.equippedBooster == nil && appState.engine.currentBubble != .fireball
        let showDoublePeek = appState.engine.companionTrait == .doublePeek && appState.engine.upcomingBubble != nil
        let nextCenter = swapScreenPos(layout: layout)

        return HStack(spacing: 4) {
            Button {
                appState.swapBubbles()
            } label: {
                VStack(spacing: 1) {
                    ZStack {
                        Circle()
                            .fill(colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.07))
                            .frame(width: bubbleSize + 8, height: bubbleSize + 8)
                        BubbleBadgeView(
                            kind: appState.engine.nextBubble,
                            symbolMode: effectiveSymbolMode,
                            diameter: bubbleSize * 0.78
                        )
                    }
                    Label("Swap", systemImage: "arrow.left.arrow.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.primary.opacity(0.82))
                        .lineLimit(1)
                }
                .frame(minWidth: 44, minHeight: 44)
                .opacity(canSwap ? 1.0 : 0.42)
            }
            .buttonStyle(.plain)
            .disabled(!canSwap)
            .accessibilityLabel("Swap bubble, next is \(appState.engine.nextBubble.accessibilityName)")
            .accessibilityHint(canSwap ? "Swaps current and next bubble" : "Unavailable while firing or while a Beam is equipped")

            if showDoublePeek, let upcoming = appState.engine.upcomingBubble {
                VStack(spacing: 1) {
                    BubbleBadgeView(
                        kind: upcoming,
                        symbolMode: effectiveSymbolMode,
                        diameter: bubbleSize * 0.56
                    )
                    Text("Then")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.primary.opacity(0.76))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Upcoming bubble after next: \(upcoming.accessibilityName)")
            }
        }
        .position(nextCenter)
    }

    private func drawScene(
        in context: inout GraphicsContext,
        size: CGSize,
        layout: BoardLayout,
        time: Double
    ) {
        let dark = colorScheme == .dark
        let engine = appState.engine
        let animTime = reduceMotion ? 0.0 : time
        let camTop = appState.displayCameraTopRow

        let shakeOffset: CGSize
        if !reduceMotion && appState.shakeTimeRemaining > 0 {
            let amp = CGFloat(appState.shakeTimeRemaining / 0.24) * 5.0
            shakeOffset = CGSize(
                width: CGFloat(sin(time * 75.0)) * amp,
                height: CGFloat(cos(time * 63.0)) * amp * 0.6
            )
        } else {
            shakeOffset = .zero
        }

        context.translateBy(x: shakeOffset.width, y: shakeOffset.height)

        let boardRect = layout.boardRect
        let boardPath = RoundedRectangle(cornerRadius: 20, style: .continuous).path(in: boardRect)

        // Warm archival parchment / dark forest glass playfield frame
        let hasCustomBackdrop = ArtAssets.image(named: engine.worldTheme.backdropAssetName) != nil
        let frameFill: Color = dark
            ? Color.black.opacity(hasCustomBackdrop ? 0.28 : 0.38)
            : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(hasCustomBackdrop ? 0.56 : 0.74)
        context.fill(boardPath, with: .color(frameFill))
        context.stroke(
            boardPath,
            with: .color(
                increaseContrast
                    ? (dark ? Color.white.opacity(0.65) : Color.black.opacity(0.55))
                    : (dark ? Color.white.opacity(0.20) : Color(red: 0.42, green: 0.36, blue: 0.28).opacity(0.22))
            ),
            lineWidth: increaseContrast ? 2.4 : 1.5
        )

        context.drawLayer { layer in
            layer.clip(to: boardPath)

            // 1. Living Wingspan Botanical Backdrop (#7)
            BubblePalette.drawLivingWorldBackdrop(
                in: &layer,
                rect: boardRect,
                world: engine.worldTheme,
                dark: dark,
                time: animTime,
                reduceMotion: reduceMotion
            )

            // 2. World-themed descending sanctuary ceiling lintel & imminent-drop warning bar
            let ceilingImminent: Bool
            switch engine.mode {
            case .puzzle, .daily:
                if engine.ceilingDropInterval != nil {
                    ceilingImminent = engine.shotsUntilCeilingDrop == 1 && engine.status == .ready
                } else {
                    ceilingImminent = false
                }
            case .endless:
                ceilingImminent = false
            }

            let ceilingBottomY = layout.toScreenY(engine.grid.ceilingY(), cameraTopRow: camTop)
            drawThemedCeiling(
                in: &layer,
                boardRect: boardRect,
                ceilingBottomY: ceilingBottomY,
                world: engine.worldTheme,
                ceilingImminent: ceilingImminent,
                dark: dark,
                time: time
            )

            // 3. Danger-Zone Heartbeat (#9)
            let inDanger = engine.isInDangerZone && engine.status != .won
            let dangerY = layout.toScreenY(HexGrid.dangerLineY)
            let heartbeat = inDanger
                ? (reduceMotion ? 0.85 : (0.55 + 0.45 * pow(0.5 + 0.5 * sin(time * 6.5), 2.0)))
                : 0.0
            if inDanger {
                let warnRect = CGRect(x: boardRect.minX, y: dangerY - layout.scale * 3.5, width: boardRect.width, height: layout.scale * 3.5)
                layer.fill(
                    Path(warnRect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, Color.red.opacity(0.18 * heartbeat)]),
                        startPoint: CGPoint(x: warnRect.midX, y: warnRect.minY),
                        endPoint: CGPoint(x: warnRect.midX, y: warnRect.maxY)
                    )
                )
            }
            var dangerPath = Path()
            dangerPath.move(to: CGPoint(x: boardRect.minX + 10, y: dangerY))
            dangerPath.addLine(to: CGPoint(x: boardRect.maxX - 10, y: dangerY))
            let dangerOpacity = inDanger ? (0.45 + 0.50 * heartbeat) : (increaseContrast ? 0.72 : (dark ? 0.50 : 0.42))
            layer.stroke(
                dangerPath,
                with: .color(Color.red.opacity(dangerOpacity)),
                style: StrokeStyle(lineWidth: inDanger ? 2.8 : 2.0, lineCap: .round, dash: [7, 6])
            )

            // 4. Tactile Woven Foraging Floor Baskets (#2)
            drawFloorBuckets(in: &layer, layout: layout, dark: dark)

            let screenRadius = layout.scale * CGFloat(HexGrid.bubbleRadius) * 0.96

            // 5. 1-bounce dotted aim guide or straight Column Beam preview (hidden briefly while camera is gliding)
            let isCameraSettled = abs(camTop - engine.cameraTopRow) < 0.05
            let liveAimGuide = isCameraSettled ? appState.cachedAimGuide() : nil
            if let guide = liveAimGuide {
                drawAimGuide(
                    in: &layer,
                    guide: guide,
                    engine: engine,
                    layout: layout,
                    screenRadius: screenRadius,
                    cameraTopRow: engine.cameraTopRow,
                    dark: dark,
                    time: animTime
                )
            }

            // Build quick lookup for 2-ring damped hex neighbor snap ripples
            var rippleOffsets: [HexCoord: CGPoint] = [:]
            if !reduceMotion && !appState.snapRipples.isEmpty {
                for ripple in appState.snapRipples where ripple.delay <= 0 {
                    let p = ripple.age / ripple.duration
                    let amp = CGFloat(sin(p * .pi) * (1.0 - p) * ripple.amplitudeScale) * screenRadius * 0.24
                    let prev = rippleOffsets[ripple.coord] ?? .zero
                    rippleOffsets[ripple.coord] = CGPoint(
                        x: prev.x + CGFloat(ripple.dx) * amp,
                        y: prev.y + CGFloat(ripple.dy) * amp
                    )
                }
            }

            // 6. Settled board bubbles (with camera scroll, snap ripples, match/beam glow, lantern halos, and danger tremor)
            let shimmerX: CGFloat = (!reduceMotion && ceilingImminent) ? CGFloat(sin(time * 28.0)) * 1.4 : 0
            let previewMatches = liveAimGuide?.predictedMatchCoords ?? []
            let previewBeamCoords = liveAimGuide?.predictedBeamCoords ?? []
            let beamHighlightColor: Color = (engine.equippedBooster == .superBeam)
                ? BubblePalette.superBeamGold
                : BubblePalette.beamCyan
            let lanternCoords = engine.remainingLanternCoords
            let previewPulse = reduceMotion ? 0.78 : (0.55 + 0.45 * sin(time * 8.0))
            let lanternPulse = reduceMotion ? 0.85 : (0.68 + 0.32 * sin(time * 5.2))
            for (coord, kind) in engine.grid.cells {
                let pt = layout.toScreenPoint(engine.grid.center(for: coord), cameraTopRow: camTop)
                if pt.y < boardRect.minY - screenRadius * 2.2 {
                    continue
                }
                let visualRow = coord.row + engine.grid.ceilingDropOffset
                let dangerTremor: CGFloat = (!reduceMotion && inDanger && Double(visualRow) - camTop >= Double(HexGrid.dangerRow - 2))
                    ? CGFloat(sin(time * 36.0 + Double(coord.col))) * 1.1
                    : 0
                let ripple = rippleOffsets[coord] ?? .zero
                let drawCenter = CGPoint(
                    x: pt.x + shimmerX + dangerTremor + ripple.x,
                    y: pt.y + ripple.y
                )

                if previewBeamCoords.contains(coord) {
                    let haloR = screenRadius * 1.18
                    let haloRect = CGRect(x: drawCenter.x - haloR, y: drawCenter.y - haloR, width: haloR * 2, height: haloR * 2)
                    layer.stroke(
                        Path(ellipseIn: haloRect),
                        with: .color(beamHighlightColor.opacity(0.88 * previewPulse)),
                        lineWidth: max(2.2, screenRadius * 0.20)
                    )
                } else if previewMatches.contains(coord) {
                    let haloR = screenRadius * 1.16
                    let haloRect = CGRect(x: drawCenter.x - haloR, y: drawCenter.y - haloR, width: haloR * 2, height: haloR * 2)
                    layer.stroke(
                        Path(ellipseIn: haloRect),
                        with: .color(Color.white.opacity(0.65 * previewPulse)),
                        lineWidth: max(2.0, screenRadius * 0.16)
                    )
                }

                BubblePalette.drawBubble(
                    in: &layer,
                    kind: kind,
                    center: drawCenter,
                    radius: screenRadius,
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )

                // Golden firefly-lantern rescue emblem on target bubbles
                if lanternCoords.contains(coord) {
                    let glowR = screenRadius * 1.28
                    let glowRect = CGRect(x: drawCenter.x - glowR, y: drawCenter.y - glowR, width: glowR * 2, height: glowR * 2)
                    layer.fill(
                        Path(ellipseIn: glowRect),
                        with: .radialGradient(
                            Gradient(colors: [Color(red: 1.0, green: 0.92, blue: 0.42).opacity(0.45 * lanternPulse), .clear]),
                            center: drawCenter,
                            startRadius: screenRadius * 0.4,
                            endRadius: glowR
                        )
                    )
                    let ringR = screenRadius * 1.08
                    layer.stroke(
                        Path(ellipseIn: CGRect(x: drawCenter.x - ringR, y: drawCenter.y - ringR, width: ringR * 2, height: ringR * 2)),
                        with: .color(Color(red: 1.0, green: 0.86, blue: 0.24).opacity(0.95)),
                        lineWidth: max(2.2, screenRadius * 0.16)
                    )
                    // Bright firefly lantern diamond spark at top rim
                    let sparkCenter = CGPoint(x: drawCenter.x, y: drawCenter.y - screenRadius * 0.88)
                    let sr = max(3.2, screenRadius * 0.30)
                    var spark = Path()
                    spark.move(to: CGPoint(x: sparkCenter.x, y: sparkCenter.y - sr))
                    spark.addLine(to: CGPoint(x: sparkCenter.x + sr * 0.72, y: sparkCenter.y))
                    spark.addLine(to: CGPoint(x: sparkCenter.x, y: sparkCenter.y + sr))
                    spark.addLine(to: CGPoint(x: sparkCenter.x - sr * 0.72, y: sparkCenter.y))
                    spark.closeSubpath()
                    layer.fill(spark, with: .color(Color(red: 1.0, green: 0.96, blue: 0.62)))
                    layer.stroke(spark, with: .color(Color(red: 0.85, green: 0.52, blue: 0.06)), lineWidth: 1.0)
                }
            }

            // Subtle top mist edge & hidden-row indicator when tall level is scrolled down
            if camTop > 0.05 {
                let mistH = layout.scale * 1.5
                let mistRect = CGRect(x: boardRect.minX, y: boardRect.minY, width: boardRect.width, height: mistH)
                let mistBase = dark ? Color(red: 0.05, green: 0.08, blue: 0.08) : Color(red: 0.96, green: 0.95, blue: 0.90)
                layer.fill(
                    Path(mistRect),
                    with: .linearGradient(
                        Gradient(colors: [mistBase.opacity(0.78), mistBase.opacity(0.0)]),
                        startPoint: CGPoint(x: mistRect.midX, y: mistRect.minY),
                        endPoint: CGPoint(x: mistRect.midX, y: mistRect.maxY)
                    )
                )
                let hiddenRows = max(1, Int(ceil(camTop)))
                let pillText = Text("▲ \(hiddenRows) row\(hiddenRows == 1 ? "" : "s") above")
                    .font(.system(size: max(10, min(12, layout.scale * 0.65)), weight: .bold, design: .rounded))
                    .foregroundColor(dark ? .white.opacity(0.92) : Color(red: 0.22, green: 0.18, blue: 0.12).opacity(0.92))
                let pillW: CGFloat = max(92, layout.scale * 6.2)
                let pillH: CGFloat = 20
                let pillRect = CGRect(
                    x: boardRect.midX - pillW * 0.5,
                    y: boardRect.minY + 5,
                    width: pillW,
                    height: pillH
                )
                layer.fill(
                    Capsule().path(in: pillRect),
                    with: .color(dark ? Color.black.opacity(0.58) : Color.white.opacity(0.78))
                )
                layer.draw(pillText, at: CGPoint(x: pillRect.midX, y: pillRect.midY), anchor: .center)
            }

            // 7. Horizontal Lightning Beams (#6) & Column / Super Beams
            for beam in appState.lightningBeams {
                let alpha = max(0, 1.0 - (beam.age / beam.duration))
                let y = layout.toScreenY(beam.boardY, cameraTopRow: camTop)
                var bolt = Path()
                bolt.move(to: CGPoint(x: boardRect.minX, y: y))
                for seg in 1...14 {
                    let frac = Double(seg) / 14.0
                    let x = boardRect.minX + boardRect.width * frac
                    let jitter = (seg == 14 || reduceMotion) ? 0.0 : sin(Double(seg) * 9.3 + time * 40.0) * Double(screenRadius) * 0.55
                    bolt.addLine(to: CGPoint(x: x, y: y + CGFloat(jitter)))
                }
                layer.stroke(bolt, with: .color(Color.cyan.opacity(alpha * 0.7)), lineWidth: max(6, screenRadius * 0.55))
                layer.stroke(bolt, with: .color(Color.white.opacity(alpha)), lineWidth: max(2.2, screenRadius * 0.22))
            }

            for beam in appState.columnBeams {
                // Empirical sweep-in (0.10s) -> bright core hold (0.25s) -> smooth taper fade (0.55s)
                let sweepFrac = min(1.0, beam.age / 0.10)
                let fade: Double = beam.age < 0.35
                    ? 1.0
                    : max(0.0, 1.0 - ((beam.age - 0.35) / max(0.05, beam.duration - 0.35)))
                let p = min(1.0, beam.age / beam.duration)
                let originPt = layout.toScreenPoint(beam.origin)
                let fullEndPt = layout.toScreenPoint(beam.endpoint)
                let endPt = CGPoint(
                    x: originPt.x + (fullEndPt.x - originPt.x) * CGFloat(sweepFrac),
                    y: originPt.y + (fullEndPt.y - originPt.y) * CGFloat(sweepFrac)
                )
                let isSuper = (beam.kind == .superBeam)
                let primary = isSuper ? BubblePalette.superBeamGold : BubblePalette.beamCyan
                let secondary = isSuper ? BubblePalette.beamCyan : Color.white
                let fullWidth = CGFloat(isSuper ? Ballistics.superBeamHitRadius : Ballistics.beamHitRadius) * layout.scale * 2.0

                var ray = Path()
                ray.move(to: originPt)
                ray.addLine(to: endPt)

                layer.stroke(
                    ray,
                    with: .color(primary.opacity(fade * 0.34)),
                    style: StrokeStyle(lineWidth: fullWidth * CGFloat(1.10 - 0.30 * p), lineCap: .round)
                )
                layer.stroke(
                    ray,
                    with: .color(primary.opacity(fade * 0.85)),
                    style: StrokeStyle(lineWidth: max(6.0, fullWidth * 0.48 * CGFloat(1.05 - 0.25 * p)), lineCap: .round)
                )
                layer.stroke(
                    ray,
                    with: .color(secondary.opacity(fade)),
                    style: StrokeStyle(lineWidth: max(2.4, fullWidth * 0.18 * CGFloat(1.0 - 0.20 * p)), lineCap: .round)
                )

                if !reduceMotion {
                    let shockR = screenRadius * CGFloat(0.9 + p * (isSuper ? 3.2 : 2.2))
                    for centerPt in [originPt, endPt] {
                        let shockRect = CGRect(x: centerPt.x - shockR, y: centerPt.y - shockR, width: shockR * 2, height: shockR * 2)
                        layer.stroke(
                            Path(ellipseIn: shockRect),
                            with: .color(primary.opacity(fade * 0.78)),
                            lineWidth: max(1.5, 3.5 * CGFloat(fade))
                        )
                    }
                }
            }

            // 7b. Staggered popping bubbles (85ms 1.0x -> 1.30x swell before burst) & Black Hole swallows & Bomb 3-layer explosions
            for popping in appState.poppingBubbles {
                let pt = layout.toScreenPoint(popping.position, cameraTopRow: camTop)
                let scale: CGFloat = popping.delay > 0
                    ? 1.0
                    : CGFloat(1.0 + 0.30 * min(1.0, popping.age / popping.swellDuration))
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: popping.kind,
                    center: pt,
                    radius: screenRadius * scale,
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
            }

            for swallow in appState.blackHoleSwallows {
                let t = min(1.0, max(0.0, swallow.age / swallow.duration))
                let sPt = layout.toScreenPoint(swallow.start, cameraTopRow: camTop)
                let tPt = layout.toScreenPoint(swallow.target, cameraTopRow: camTop)
                let spiralR = (1.0 - t) * Double(screenRadius) * 0.65
                let angle = t * .pi * 3.5
                let pos = CGPoint(
                    x: sPt.x + (tPt.x - sPt.x) * CGFloat(t) + CGFloat(cos(angle) * spiralR),
                    y: sPt.y + (tPt.y - sPt.y) * CGFloat(t) + CGFloat(sin(angle) * spiralR)
                )
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: swallow.kind,
                    center: pos,
                    radius: max(1.0, screenRadius * CGFloat(1.0 - t * 0.88)),
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
            }

            for blast in appState.bombBlasts {
                let center = layout.toScreenPoint(blast.position, cameraTopRow: camTop)
                let p = min(1.0, blast.age / blast.duration)
                if blast.age < 0.10 {
                    let flashA = 1.0 - blast.age / 0.10
                    let r = screenRadius * CGFloat(2.4 + (blast.age / 0.10) * 1.4)
                    layer.fill(
                        Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                        with: .color(Color.white.opacity(flashA * 0.88))
                    )
                }
                if blast.age < 0.35 {
                    let cloudP = blast.age / 0.35
                    let cloudR = screenRadius * CGFloat(1.5 + cloudP * 3.0)
                    layer.fill(
                        Path(ellipseIn: CGRect(x: center.x - cloudR, y: center.y - cloudR, width: cloudR * 2, height: cloudR * 2)),
                        with: .radialGradient(
                            Gradient(colors: [Color.yellow.opacity(0.65 * (1 - cloudP)), Color.orange.opacity(0.55 * (1 - cloudP)), .clear]),
                            center: center, startRadius: screenRadius * 0.4, endRadius: cloudR
                        )
                    )
                }
                let ringR = screenRadius * CGFloat(1.6 + p * 3.6)
                layer.stroke(
                    Path(ellipseIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2)),
                    with: .color(Color.yellow.opacity(max(0.0, (1.0 - p) * 0.85))),
                    lineWidth: max(2.0, 5.0 * CGFloat(1.0 - p))
                )
            }

            // 8. Falling detached bubbles (viewport space) with squash-and-stretch
            for falling in appState.fallingBubbles {
                let pt = layout.toScreenPoint(falling.position)
                let stretchY: CGFloat = reduceMotion ? 1.0 : CGFloat(1.0 + min(0.22, abs(falling.vy) * 0.006))
                let stretchX: CGFloat = 1.0 / stretchY
                let fade = falling.bounceCount >= 1
                    ? max(0.35, 1.0 - max(0.0, falling.position.y - HexGrid.bucketTopY) * 0.55)
                    : 1.0
                layer.drawLayer { bubbleLayer in
                    bubbleLayer.opacity = fade
                    bubbleLayer.translateBy(x: pt.x, y: pt.y)
                    bubbleLayer.scaleBy(x: stretchX, y: stretchY)
                    BubblePalette.drawBubble(
                        in: &bubbleLayer,
                        kind: falling.kind,
                        center: .zero,
                        radius: screenRadius * 0.94,
                        symbolMode: effectiveSymbolMode,
                        time: animTime,
                        increaseContrast: increaseContrast,
                        dark: dark
                    )
                }
            }

            // 9. Pop burst rings, crisp flash cores & botanical petal sparkles
            for burst in appState.popBursts {
                let progress = burst.age / burst.duration
                let center = layout.toScreenPoint(burst.position, cameraTopRow: burst.isViewportSpace ? 0.0 : camTop)
                let ringR = screenRadius * (0.72 + CGFloat(progress) * (reduceMotion ? 0.45 : 1.42))
                let alpha = max(0, 1.0 - progress)

                if burst.age < 0.10 {
                    let flashP = 1.0 - (burst.age / 0.10)
                    let outerR = screenRadius * CGFloat(1.05 + (burst.age / 0.10) * 0.42)
                    let innerR = screenRadius * 0.62
                    layer.fill(
                        Path(ellipseIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)),
                        with: .color(burst.color.opacity(flashP * 0.55))
                    )
                    layer.fill(
                        Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)),
                        with: .color(Color.white.opacity(flashP * 0.92))
                    )
                }

                let ring = Path(ellipseIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
                layer.stroke(ring, with: .color(burst.color.opacity(alpha * 0.9)), lineWidth: max(1.5, 4.0 * CGFloat(alpha)))
                if !reduceMotion {
                    for i in 0..<6 {
                        let angle = Double(i) * (.pi / 3.0) + progress * 0.65
                        let dist = screenRadius * (0.42 + CGFloat(progress) * 1.65)
                        let sp = CGPoint(x: center.x + CGFloat(cos(angle)) * dist, y: center.y + CGFloat(sin(angle)) * dist)
                        let petalLen = max(2.8, screenRadius * 0.42 * CGFloat(alpha))
                        let petalW = max(1.5, screenRadius * 0.18 * CGFloat(alpha))
                        let tip = CGPoint(x: sp.x + CGFloat(cos(angle)) * petalLen, y: sp.y + CGFloat(sin(angle)) * petalLen)
                        let mid = CGPoint(x: (sp.x + tip.x) * 0.5, y: (sp.y + tip.y) * 0.5)
                        let px = CGFloat(-sin(angle)) * petalW
                        let py = CGFloat(cos(angle)) * petalW
                        var petal = Path()
                        petal.move(to: sp)
                        petal.addQuadCurve(to: tip, control: CGPoint(x: mid.x + px, y: mid.y + py))
                        petal.addQuadCurve(to: sp, control: CGPoint(x: mid.x - px, y: mid.y - py))
                        layer.fill(petal, with: .color(burst.color.opacity(alpha * 0.92)))
                    }
                }
            }

            // 10. In-flight projectile (with tapered comet motion-streak trail)
            if appState.projectileTrail.count >= 2 {
                let trailColor = (engine.activeProjectile?.kind == .fireball) ? Color.orange : Color.white
                for i in 1..<appState.projectileTrail.count {
                    let prev = appState.projectileTrail[i - 1]
                    let curr = appState.projectileTrail[i]
                    let fade = max(0.0, 1.0 - (curr.age / curr.duration))
                    let frac = Double(i) / Double(max(1, appState.projectileTrail.count - 1))
                    let p0 = layout.toScreenPoint(prev.point, cameraTopRow: camTop)
                    let p1 = layout.toScreenPoint(curr.point, cameraTopRow: camTop)
                    var seg = Path()
                    seg.move(to: p0)
                    seg.addLine(to: p1)
                    layer.stroke(
                        seg,
                        with: .color(trailColor.opacity(fade * frac * 0.58)),
                        style: StrokeStyle(lineWidth: max(1.5, screenRadius * CGFloat(0.28 + 0.90 * frac)), lineCap: .round)
                    )
                }
            }
            if let projectile = engine.activeProjectile {
                let pt = layout.toScreenPoint(projectile.position, cameraTopRow: camTop)
                if projectile.kind == .fireball && !reduceMotion {
                    let speed = max(1.0, hypot(projectile.velocity.dx, projectile.velocity.dy))
                    let nx = projectile.velocity.dx / speed
                    let ny = projectile.velocity.dy / speed
                    for tail in 1...5 {
                        let offset = Double(tail) * 0.55
                        let tp = layout.toScreenPoint(
                            Point2D(x: projectile.position.x - nx * offset, y: projectile.position.y - ny * offset),
                            cameraTopRow: camTop
                        )
                        let tr = screenRadius * CGFloat(1.0 - Double(tail) * 0.14)
                        layer.fill(
                            Path(ellipseIn: CGRect(x: tp.x - tr, y: tp.y - tr, width: tr * 2, height: tr * 2)),
                            with: .color(Color.orange.opacity(0.45 - Double(tail) * 0.08))
                        )
                    }
                }
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: projectile.kind,
                    center: pt,
                    radius: screenRadius,
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
            }

            // 10.5. Glowing energy orbs curving into Booster Dock slots
            for orb in appState.energyOrbs {
                let t = min(1.0, max(0.0, orb.age / orb.duration))
                let eased = t * t * (3.0 - 2.0 * t)
                let startPt = layout.toScreenPoint(orb.startPoint, cameraTopRow: orb.isStartViewportSpace ? 0.0 : camTop)
                let endPt = layout.toScreenPoint(orb.targetPoint)
                let ctrl = CGPoint(
                    x: (startPt.x + endPt.x) * 0.5 + CGFloat(orb.arcBias) * layout.scale * 3.4,
                    y: min(startPt.y, endPt.y) - layout.scale * 2.4
                )
                let pos = quadBezier(p0: startPt, p1: ctrl, p2: endPt, t: CGFloat(eased))
                if !reduceMotion {
                    for step in 1...3 {
                        let trailT = max(0.0, CGFloat(eased) - CGFloat(step) * 0.07)
                        let tp = quadBezier(p0: startPt, p1: ctrl, p2: endPt, t: trailT)
                        let tr = max(2.0, screenRadius * (0.36 - CGFloat(step) * 0.07))
                        layer.fill(
                            Path(ellipseIn: CGRect(x: tp.x - tr, y: tp.y - tr, width: tr * 2, height: tr * 2)),
                            with: .color(orb.color.opacity(0.46 - Double(step) * 0.10))
                        )
                    }
                }
                let orbR = max(3.2, screenRadius * 0.42)
                layer.fill(
                    Path(ellipseIn: CGRect(x: pos.x - orbR * 1.45, y: pos.y - orbR * 1.45, width: orbR * 2.9, height: orbR * 2.9)),
                    with: .color(orb.color.opacity(0.42))
                )
                layer.fill(
                    Path(ellipseIn: CGRect(x: pos.x - orbR, y: pos.y - orbR, width: orbR * 2, height: orbR * 2)),
                    with: .color(.white.opacity(0.95))
                )
            }

            // 11. Live animated Animal Companion beside the launcher (when no PNG override is bundled)
            if ArtAssets.image(named: appState.activeCompanion.assetName) == nil {
                let companionPos = companionScreenPos(layout: layout)
                let companionSize = min(max(36, layout.scale * 2.65), 56)
                WingspanArtwork.drawCompanion(
                    in: &layer,
                    world: appState.activeCompanion.world,
                    center: companionPos,
                    size: companionSize,
                    mood: appState.companionMood,
                    aimAngleRadians: engine.aimAngleRadians,
                    time: animTime,
                    reduceMotion: reduceMotion
                )
            }

            // 12. Launcher cradle + Beam Charge Ring (#5)
            drawLauncher(in: &layer, engine: engine, layout: layout, screenRadius: screenRadius, dark: dark, time: animTime)

            // 13. Victory celebration confetti rain, Finale Fireworks & Flying Stars
            if !reduceMotion {
                for piece in appState.victoryConfetti {
                    let pt = layout.toScreenPoint(piece.position)
                    let alpha = max(0, 1.0 - (piece.age / piece.duration))
                    let r = CGFloat(piece.radius) * layout.scale
                    layer.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                        with: .color(piece.color.opacity(alpha))
                    )
                }
                for fw in appState.finaleBubbles where fw.hasLaunched && !fw.hasBurst {
                    let pt = layout.toScreenPoint(fw.position)
                    let r = screenRadius * 0.92
                    layer.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r * 1.35, y: pt.y - r * 1.35, width: r * 2.7, height: r * 2.7)),
                        with: .color(fw.color.opacity(0.32))
                    )
                    layer.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                        with: .color(fw.color.opacity(0.95))
                    )
                    layer.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r * 0.42, y: pt.y - r * 0.52, width: r * 0.52, height: r * 0.30)),
                        with: .color(.white.opacity(0.75))
                    )
                }
                for starFx in appState.starFlyEffects {
                    let t = min(1.0, max(0.0, starFx.age / starFx.duration))
                    let eased = 1.0 - pow(1.0 - t, 3.0)
                    let sPt = layout.toScreenPoint(starFx.startPoint)
                    let ePt = layout.toScreenPoint(starFx.targetPoint)
                    let ctrl = CGPoint(x: (sPt.x + ePt.x) * 0.5, y: min(sPt.y, ePt.y) - layout.scale * 2.5)
                    let pos = quadBezier(p0: sPt, p1: ctrl, p2: ePt, t: CGFloat(eased))
                    let starScale = CGFloat(1.0 + 0.55 * sin(t * .pi))
                    let label = Text("★")
                        .font(.system(size: max(18, layout.scale * 1.5) * starScale, weight: .black))
                        .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.16).opacity(max(0.2, 1.0 - t * 0.35)))
                    layer.draw(label, at: pos, anchor: .center)
                }
            }

            if appState.objectivePillRemaining > 0 && appState.openingPanElapsed < 0 {
                let pAlpha = min(1.0, appState.objectivePillRemaining / 0.25)
                let center = CGPoint(x: boardRect.midX, y: boardRect.midY)
                let pillW = min(boardRect.width - 28, max(190, layout.scale * 14.0))
                let pillH: CGFloat = 40
                let pillRect = CGRect(x: center.x - pillW * 0.5, y: center.y - pillH * 0.5, width: pillW, height: pillH)
                layer.fill(
                    Capsule().path(in: pillRect),
                    with: .color((dark ? Color.black : Color(red: 0.99, green: 0.96, blue: 0.90)).opacity(0.92 * pAlpha))
                )
                layer.stroke(
                    Capsule().path(in: pillRect),
                    with: .color(BubblePalette.worldAccent(for: engine.worldTheme).opacity(0.85 * pAlpha)),
                    lineWidth: 2.0
                )
                let objText = Text(engine.objectiveSummary)
                    .font(.system(size: max(13, layout.scale * 0.88), weight: .bold, design: .rounded))
                    .foregroundColor((dark ? Color.white : Color(red: 0.18, green: 0.14, blue: 0.10)).opacity(pAlpha))
                layer.draw(objText, at: center, anchor: .center)
            }

            if appState.stageClearBannerRemaining > 0 {
                let alpha = min(1.0, appState.stageClearBannerRemaining / 0.25)
                let center = CGPoint(x: boardRect.midX, y: boardRect.midY - layout.scale * 2.0)
                let title = Text("STAGE CLEAR!")
                    .font(.system(size: max(22, layout.scale * 1.9), weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.86, blue: 0.22).opacity(alpha))
                let shadow = Text("STAGE CLEAR!")
                    .font(.system(size: max(22, layout.scale * 1.9), weight: .black, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.65 * alpha))
                layer.draw(shadow, at: CGPoint(x: center.x + 2, y: center.y + 2.5), anchor: .center)
                layer.draw(title, at: center, anchor: .center)
            }

            // 14. Floating score callouts & bonus banners
            for callout in appState.scoreCallouts {
                let pt = layout.toScreenPoint(callout.position, cameraTopRow: callout.isViewportSpace ? 0.0 : camTop)
                let alpha = max(0, 1.0 - (callout.age / callout.duration))
                let fontSize = callout.isBanner
                    ? max(13, layout.scale * 0.98)
                    : max(11, layout.scale * 0.78)
                let text = Text(callout.text)
                    .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                    .foregroundColor(callout.accent.opacity(alpha))
                if callout.isBanner {
                    let shadow = Text(callout.text)
                        .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                        .foregroundColor((dark ? Color.black : Color.white).opacity(alpha * 0.75))
                    layer.draw(shadow, at: CGPoint(x: pt.x + 1.0, y: pt.y + 1.2), anchor: .center)
                }
                layer.draw(text, at: pt, anchor: .center)
            }

            // 15. Bold Combo Banners
            for banner in appState.comboBanners {
                let p = banner.age / banner.duration
                let alpha = max(0, 1.0 - p)
                let popScale: CGFloat = reduceMotion ? 1.0 : CGFloat(min(1.08, 0.75 + banner.age * 3.5))
                let pt = layout.toScreenPoint(banner.position)
                let bannerText = "COMBO x\(banner.comboCount)! \(banner.multiplierText)"
                let label = Text(bannerText)
                    .font(.system(size: max(14, layout.scale * 1.05) * popScale, weight: .black, design: .rounded))
                    .foregroundColor(Color.white.opacity(alpha))
                let pillW = max(130, layout.scale * 8.8) * popScale
                let pillH = max(24, layout.scale * 1.55) * popScale
                let pillRect = CGRect(x: pt.x - pillW * 0.5, y: pt.y - pillH * 0.5, width: pillW, height: pillH)
                layer.fill(
                    Capsule().path(in: pillRect),
                    with: .color(Color(red: 0.94, green: 0.44, blue: 0.08).opacity(alpha * 0.88))
                )
                layer.stroke(
                    Capsule().path(in: pillRect),
                    with: .color(Color.white.opacity(alpha * 0.85)),
                    lineWidth: 1.5
                )
                layer.draw(label, at: pt, anchor: .center)
            }

            if appState.isDragCancelled {
                let hintPos = layout.toScreenPoint(Point2D(x: HexGrid.boardWidth * 0.5, y: HexGrid.dangerLineY - 1.1))
                let hint = Text("Release to cancel shot")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(dark ? .white.opacity(0.85) : .black.opacity(0.75))
                layer.draw(hint, at: hintPos, anchor: .center)
            }
        }
    }

    private func drawThemedCeiling(
        in context: inout GraphicsContext,
        boardRect: CGRect,
        ceilingBottomY: CGFloat,
        world: WorldTheme,
        ceilingImminent: Bool,
        dark: Bool,
        time: Double
    ) {
        let warnPulse = reduceMotion ? 0.90 : (0.65 + 0.35 * sin(time * 12.0))
        if ceilingBottomY > boardRect.minY {
            let ceilingRect = CGRect(
                x: boardRect.minX,
                y: boardRect.minY,
                width: boardRect.width,
                height: ceilingBottomY - boardRect.minY
            )
            let colors: [Color]
            let stripeColor: Color
            switch world {
            case .redPandaGrove: // Woven Himalayan bamboo lintel
                colors = dark
                    ? [Color(red: 0.16, green: 0.25, blue: 0.18), Color(red: 0.11, green: 0.18, blue: 0.13)]
                    : [Color(red: 0.76, green: 0.83, blue: 0.69), Color(red: 0.61, green: 0.71, blue: 0.54)]
                stripeColor = dark ? Color(red: 0.34, green: 0.50, blue: 0.36).opacity(0.32) : Color(red: 0.32, green: 0.44, blue: 0.28).opacity(0.28)
            case .sunlitCatLoft: // Warm sunlit cedar loft rafter
                colors = dark
                    ? [Color(red: 0.26, green: 0.19, blue: 0.15), Color(red: 0.18, green: 0.13, blue: 0.10)]
                    : [Color(red: 0.85, green: 0.72, blue: 0.56), Color(red: 0.74, green: 0.58, blue: 0.42)]
                stripeColor = dark ? Color(red: 0.52, green: 0.38, blue: 0.26).opacity(0.26) : Color(red: 0.48, green: 0.33, blue: 0.20).opacity(0.22)
            case .songbirdCanopy: // Blossoming woodland bough
                colors = dark
                    ? [Color(red: 0.18, green: 0.18, blue: 0.28), Color(red: 0.12, green: 0.13, blue: 0.22)]
                    : [Color(red: 0.78, green: 0.76, blue: 0.82), Color(red: 0.66, green: 0.65, blue: 0.74)]
                stripeColor = dark ? Color(red: 0.78, green: 0.58, blue: 0.68).opacity(0.24) : Color(red: 0.52, green: 0.42, blue: 0.48).opacity(0.22)
            }

            context.fill(
                Path(ceilingRect),
                with: .linearGradient(
                    Gradient(colors: colors),
                    startPoint: CGPoint(x: ceilingRect.minX, y: ceilingRect.minY),
                    endPoint: CGPoint(x: ceilingRect.minX, y: ceilingRect.maxY)
                )
            )

            // Subtle natural grain / bamboo culm lines
            let step: CGFloat = 12
            var y = ceilingRect.minY + 6
            while y < ceilingRect.maxY - 3 {
                var grain = Path()
                grain.move(to: CGPoint(x: ceilingRect.minX, y: y))
                grain.addLine(to: CGPoint(x: ceilingRect.maxX, y: y))
                context.stroke(grain, with: .color(stripeColor), lineWidth: 1.0)
                y += step
            }
            if world == .redPandaGrove {
                let joints = 5
                for j in 1..<joints {
                    let x = ceilingRect.minX + ceilingRect.width * (CGFloat(j) / CGFloat(joints))
                    var node = Path()
                    node.move(to: CGPoint(x: x, y: ceilingRect.minY))
                    node.addLine(to: CGPoint(x: x, y: ceilingRect.maxY - 2))
                    context.stroke(node, with: .color(stripeColor), lineWidth: 1.5)
                }
            }

            let barColor = ceilingImminent
                ? Color.orange.opacity(warnPulse)
                : BubblePalette.worldAccent(for: world).opacity(dark ? 0.65 : 0.55)
            var edge = Path()
            edge.move(to: CGPoint(x: ceilingRect.minX, y: ceilingRect.maxY - 1.5))
            edge.addLine(to: CGPoint(x: ceilingRect.maxX, y: ceilingRect.maxY - 1.5))
            context.stroke(edge, with: .color(barColor), lineWidth: ceilingImminent ? 3.5 : 2.8)
        } else if ceilingImminent {
            var edge = Path()
            edge.move(to: CGPoint(x: boardRect.minX, y: boardRect.minY + 2.0))
            edge.addLine(to: CGPoint(x: boardRect.maxX, y: boardRect.minY + 2.0))
            context.stroke(edge, with: .color(Color.orange.opacity(warnPulse)), lineWidth: 3.5)
        }
    }

    private func drawFloorBuckets(in context: inout GraphicsContext, layout: BoardLayout, dark: Bool) {
        let bucketTop = layout.toScreenY(HexGrid.bucketTopY)
        let bucketBottom = layout.boardRect.maxY
        let bucketHeight = max(14, bucketBottom - bucketTop)
        let bucketWidth = layout.boardRect.width / CGFloat(HexGrid.bucketCount)

        // Warm archival foraging-basket tones (Sage · Terracotta · Golden Honey · Terracotta · Sage)
        let baseColors: [Color] = [
            Color(red: 0.24, green: 0.56, blue: 0.40),
            Color(red: 0.72, green: 0.42, blue: 0.24),
            Color(red: 0.85, green: 0.60, blue: 0.14),
            Color(red: 0.72, green: 0.42, blue: 0.24),
            Color(red: 0.24, green: 0.56, blue: 0.40),
        ]

        for i in 0..<HexGrid.bucketCount {
            let x = layout.boardRect.minX + CGFloat(i) * bucketWidth
            let flashIntensity = appState.bucketFlashes
                .filter { $0.bucketIndex == i }
                .map { max(0.0, 1.0 - $0.age / $0.duration) }
                .max() ?? 0.0
            let bounceY: CGFloat = reduceMotion ? 0 : CGFloat(sin(flashIntensity * .pi)) * 3.0
            let rect = CGRect(x: x + 2.5, y: bucketTop + 1 + bounceY, width: bucketWidth - 5, height: max(12, bucketHeight - 2))
            let basketPath = RoundedRectangle(cornerRadius: 8, style: .continuous).path(in: rect)

            let fillOpacity = (dark ? 0.22 : 0.18) + 0.46 * flashIntensity
            context.fill(basketPath, with: .color(baseColors[i].opacity(fillOpacity)))

            // Subtle woven basket rim & horizontal weave stitch
            var lip = Path()
            lip.move(to: CGPoint(x: rect.minX + 3, y: rect.minY + 1.5))
            lip.addLine(to: CGPoint(x: rect.maxX - 3, y: rect.minY + 1.5))
            context.stroke(lip, with: .color(baseColors[i].opacity(0.62 + 0.38 * flashIntensity)), style: StrokeStyle(lineWidth: increaseContrast ? 2.8 : 2.2, lineCap: .round))

            context.stroke(
                basketPath,
                with: .color(baseColors[i].opacity(increaseContrast ? 0.78 : (0.34 + 0.42 * flashIntensity))),
                lineWidth: increaseContrast ? 1.8 : 1.1
            )

            let displayBucketVal = (i == 2 && appState.engine.companionTrait == .wideCenterBucket)
                ? Int((Double(HexGrid.bucketValues[i]) * 1.25).rounded())
                : HexGrid.bucketValues[i]
            let bucketInk: Color = dark
                ? Color.white.opacity(flashIntensity > 0.2 ? 1.0 : (increaseContrast ? 0.98 : 0.92))
                : Color(red: 0.14, green: 0.11, blue: 0.08).opacity(flashIntensity > 0.2 ? 1.0 : (increaseContrast ? 0.98 : 0.90))
            let label = Text("\(displayBucketVal)")
                .font(.system(size: max(11, min(14, layout.scale * 0.78)), weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(bucketInk)
            context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY + 1.5), anchor: .center)
        }
    }

    private func quadBezier(p0: CGPoint, p1: CGPoint, p2: CGPoint, t: CGFloat) -> CGPoint {
        let u = 1.0 - t
        let x = u * u * p0.x + 2.0 * u * t * p1.x + t * t * p2.x
        let y = u * u * p0.y + 2.0 * u * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }

    private func drawAimGuide(
        in context: inout GraphicsContext,
        guide: AimGuide,
        engine: GameEngine,
        layout: BoardLayout,
        screenRadius: CGFloat,
        cameraTopRow: Double,
        dark: Bool,
        time: Double
    ) {
        guard guide.points.count >= 2 else { return }

        if let booster = engine.equippedBooster, booster == .beam || booster == .superBeam {
            let originPt = layout.toScreenPoint(guide.points[0], cameraTopRow: cameraTopRow)
            let endPt = layout.toScreenPoint(guide.beamEndpoint ?? guide.points[1], cameraTopRow: cameraTopRow)
            let isSuper = (booster == .superBeam)
            let primary = isSuper ? BubblePalette.superBeamGold : BubblePalette.beamCyan
            let secondary = isSuper ? BubblePalette.beamCyan : Color.white
            let hitRadius = isSuper ? Ballistics.superBeamHitRadius : Ballistics.beamHitRadius
            let beamBandWidth = CGFloat(hitRadius) * layout.scale * 2.0
            let pulse = reduceMotion ? 0.90 : (0.72 + 0.28 * sin(time * 9.0))

            var laser = Path()
            laser.move(to: originPt)
            laser.addLine(to: endPt)

            context.stroke(
                laser,
                with: .color(primary.opacity(0.16 * pulse)),
                style: StrokeStyle(lineWidth: beamBandWidth, lineCap: .round)
            )
            context.stroke(
                laser,
                with: .color(primary.opacity(0.68 * pulse)),
                style: StrokeStyle(lineWidth: max(6.0, layout.scale * (isSuper ? 0.65 : 0.42)), lineCap: .round)
            )
            context.stroke(
                laser,
                with: .color(secondary.opacity(0.95)),
                style: StrokeStyle(lineWidth: max(2.2, layout.scale * 0.16), lineCap: .round)
            )

            let capR = max(5.0, screenRadius * (isSuper ? 0.95 : 0.70) * CGFloat(pulse))
            context.fill(
                Path(ellipseIn: CGRect(x: endPt.x - capR, y: endPt.y - capR, width: capR * 2, height: capR * 2)),
                with: .radialGradient(
                    Gradient(colors: [secondary.opacity(0.95), primary.opacity(0.50), .clear]),
                    center: endPt,
                    startRadius: 1.0,
                    endRadius: capR
                )
            )
            return
        }

        let activeKind: BubbleKind = {
            switch engine.equippedBooster {
            case .bomb: return .bomb
            case .rainbow: return .rainbow
            case .rowLightning: return .lightning
            default: return engine.currentBubble
            }
        }()
        let tint = BubblePalette.accentColor(for: activeKind)
        let dotSpacing: CGFloat = max(8, layout.scale * 0.68)
        let marchOffset: CGFloat = reduceMotion ? 0 : CGFloat((time * 42.0).truncatingRemainder(dividingBy: Double(dotSpacing)))
        var traveled: CGFloat = -marchOffset

        for segIndex in 0..<(guide.points.count - 1) {
            let a = layout.toScreenPoint(guide.points[segIndex], cameraTopRow: cameraTopRow)
            let b = layout.toScreenPoint(guide.points[segIndex + 1], cameraTopRow: cameraTopRow)
            let dx = b.x - a.x
            let dy = b.y - a.y
            let length = hypot(dx, dy)
            guard length > 1 else { continue }

            var dist = dotSpacing - (traveled.truncatingRemainder(dividingBy: dotSpacing) + dotSpacing).truncatingRemainder(dividingBy: dotSpacing)
            while dist < length {
                let t = dist / length
                let pt = CGPoint(x: a.x + dx * t, y: a.y + dy * t)
                let fade = segIndex == 0 ? 0.88 : max(0.30, 0.78 - Double(segIndex) * 0.14 - Double(t) * 0.25)
                let r: CGFloat = max(2.2, layout.scale * (increaseContrast ? 0.21 : 0.18))
                let dotRect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dotRect), with: .color(tint.opacity(fade)))
                context.stroke(
                    Path(ellipseIn: dotRect),
                    with: .color((dark ? Color.white : Color.black).opacity(increaseContrast ? 0.65 : fade * 0.25)),
                    lineWidth: increaseContrast ? 1.1 : 0.7
                )
                dist += dotSpacing
            }
            traveled += length

            if segIndex < guide.points.count - 2 && guide.bounced {
                let r = max(4.2, layout.scale * 0.28)
                let ring = Path(ellipseIn: CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2))
                context.stroke(ring, with: .color(tint.opacity(0.88)), lineWidth: 2)
            }
        }

        // Predicted landing hex ghost cell + 2-ring Bomb lattice or Row Lightning band
        if let snapCoord = guide.predictedSnapCoord,
           engine.grid.isRowVisible(snapCoord.row, cameraTopRow: cameraTopRow) {
            let snapPt = layout.toScreenPoint(engine.grid.center(for: snapCoord), cameraTopRow: cameraTopRow)
            if engine.equippedBooster == .bomb || engine.currentBubble == .bomb {
                // Exact 2-ring hex lattice outline (Bubble Pop! Bomb parity)
                var ringVisited: Set<HexCoord> = [snapCoord]
                var frontier: [(HexCoord, Int)] = [(snapCoord, 0)]
                while let (cur, depth) = frontier.first {
                    frontier.removeFirst()
                    let cPt = layout.toScreenPoint(engine.grid.center(for: cur), cameraTopRow: cameraTopRow)
                    let hexR = screenRadius * 1.02
                    context.stroke(
                        Path(ellipseIn: CGRect(x: cPt.x - hexR, y: cPt.y - hexR, width: hexR * 2, height: hexR * 2)),
                        with: .color(Color.white.opacity(depth == 0 ? 0.92 : 0.62)),
                        lineWidth: depth == 0 ? 2.2 : 1.4
                    )
                    if depth < 2 {
                        for n in engine.grid.neighbors(of: cur) where ringVisited.insert(n).inserted {
                            frontier.append((n, depth + 1))
                        }
                    }
                }
            } else if engine.equippedBooster == .rowLightning || engine.currentBubble == .lightning {
                let rowBandRect = CGRect(
                    x: layout.boardRect.minX,
                    y: snapPt.y - screenRadius * 1.05,
                    width: layout.boardRect.width,
                    height: screenRadius * 2.10
                )
                context.fill(Path(rowBandRect), with: .color(Color.cyan.opacity(0.22)))
                context.stroke(Path(rowBandRect), with: .color(Color.white.opacity(0.75)), lineWidth: 1.6)
            }
            let willMatch = !guide.predictedMatchCoords.isEmpty
            let pulse = reduceMotion ? 1.0 : (0.94 + 0.06 * sin(time * 7.0))
            let ghostR = screenRadius * 0.94 * CGFloat(willMatch ? pulse : 1.0)
            let ghostRect = CGRect(x: snapPt.x - ghostR, y: snapPt.y - ghostR, width: ghostR * 2, height: ghostR * 2)
            let ghostPath = Path(ellipseIn: ghostRect)
            context.fill(ghostPath, with: .color(tint.opacity(willMatch ? 0.30 : 0.16)))
            context.stroke(
                ghostPath,
                with: .color(willMatch ? (dark ? Color.white.opacity(0.92) : tint.opacity(0.95)) : tint.opacity(0.70)),
                style: StrokeStyle(
                    lineWidth: willMatch ? (increaseContrast ? 2.6 : 2.1) : (increaseContrast ? 2.0 : 1.5),
                    dash: willMatch ? [] : [4, 3]
                )
            )
        }
    }

    private func drawLauncher(
        in context: inout GraphicsContext,
        engine: GameEngine,
        layout: BoardLayout,
        screenRadius: CGFloat,
        dark: Bool,
        time: Double
    ) {
        let baseOrigin = layout.toScreenPoint(HexGrid.launcherOrigin)
        let recoilY: CGFloat = (!reduceMotion && appState.launcherRecoilElapsed >= 0)
            ? CGFloat(sin((appState.launcherRecoilElapsed / appState.launcherRecoilDuration) * .pi)) * 4.5
            : 0.0
        let origin = CGPoint(x: baseOrigin.x, y: baseOrigin.y + recoilY)
        let equippedBooster = engine.equippedBooster
        let boosterColor: Color? = {
            switch equippedBooster {
            case .beam: return BubblePalette.beamCyan
            case .superBeam: return BubblePalette.superBeamGold
            case .bomb: return Color.orange
            case .rainbow: return Color.purple
            case .rowLightning: return Color.cyan
            case nil: return nil
            }
        }()

        let pointerDist = screenRadius * 1.72
        let angle = engine.aimAngleRadians
        let tip = CGPoint(
            x: origin.x + CGFloat(cos(angle)) * pointerDist,
            y: origin.y - CGFloat(sin(angle)) * pointerDist
        )
        let perpX = CGFloat(-sin(angle))
        let perpY = CGFloat(-cos(angle))
        let baseCenter = CGPoint(
            x: origin.x + CGFloat(cos(angle)) * (screenRadius * 1.20),
            y: origin.y - CGFloat(sin(angle)) * (screenRadius * 1.20)
        )
        var arrow = Path()
        arrow.move(to: tip)
        arrow.addLine(to: CGPoint(x: baseCenter.x + perpX * screenRadius * 0.34, y: baseCenter.y + perpY * screenRadius * 0.34))
        arrow.addLine(to: CGPoint(x: baseCenter.x - perpX * screenRadius * 0.34, y: baseCenter.y - perpY * screenRadius * 0.34))
        arrow.closeSubpath()
        let pointerColor = boosterColor ?? BubblePalette.accentColor(for: engine.currentBubble)
        context.fill(arrow, with: .color(pointerColor.opacity(0.94)))

        let cradleR = screenRadius * 1.48
        let cradleRect = CGRect(x: origin.x - cradleR, y: origin.y - cradleR, width: cradleR * 2, height: cradleR * 2)
        context.fill(
            Path(ellipseIn: cradleRect),
            with: .color(dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08))
        )
        context.stroke(
            Path(ellipseIn: cradleRect),
            with: .color(
                boosterColor?.opacity(0.90)
                    ?? (dark ? Color.white.opacity(increaseContrast ? 0.58 : 0.28) : Color.black.opacity(increaseContrast ? 0.45 : 0.18))
            ),
            lineWidth: boosterColor != nil ? 2.4 : (increaseContrast ? 2.0 : 1.6)
        )

        // Bubble Pop-style curved swap arc arrows around the launcher ring
        if equippedBooster == nil {
            let arcColor = dark ? Color.white.opacity(0.32) : Color.black.opacity(0.24)
            var arc1 = Path()
            arc1.addArc(center: origin, radius: cradleR + 4.5, startAngle: .degrees(115), endAngle: .degrees(195), clockwise: false)
            context.stroke(arc1, with: .color(arcColor), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            var arc2 = Path()
            arc2.addArc(center: origin, radius: cradleR + 4.5, startAngle: .degrees(-25), endAngle: .degrees(40), clockwise: false)
            context.stroke(arc2, with: .color(arcColor), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }

        // Centered remaining shot counter inside the launcher ring (Puzzle / Daily modes)
        let displayShots: Int? = appState.displayedWinFinaleShots ?? engine.remainingShotBudget
        if let shots = displayShots {
            let urgent = shots <= 5 && engine.status == .ready
            let pulse = urgent && !reduceMotion ? (0.80 + 0.20 * sin(time * 8.0)) : 1.0
            let shotColor = urgent
                ? Color(red: 1.0, green: 0.42, blue: 0.16).opacity(pulse)
                : (dark ? Color.white.opacity(0.95) : Color(red: 0.18, green: 0.14, blue: 0.10).opacity(0.92))
            let shotText = Text("\(shots)")
                .font(.system(size: max(12, screenRadius * 0.88), weight: .black, design: .rounded).monospacedDigit())
                .foregroundColor(shotColor)
            context.draw(shotText, at: CGPoint(x: origin.x, y: origin.y + screenRadius * 0.10), anchor: .center)
        }

        let chargeFraction = Double(engine.beamCharge) / Double(max(1, engine.beamChargeThreshold))
        if chargeFraction > 0 || engine.currentBubble == .fireball {
            let fillFrac = engine.currentBubble == .fireball ? 1.0 : min(1.0, chargeFraction)
            var arc = Path()
            let start = Angle.degrees(-90)
            let end = Angle.degrees(-90 + 360.0 * fillFrac)
            arc.addArc(center: origin, radius: cradleR + 2.0, startAngle: start, endAngle: end, clockwise: false)
            let glow = (engine.beamReady || engine.currentBubble == .fireball)
                ? (reduceMotion ? 0.95 : (0.70 + 0.30 * sin(time * 10.0)))
                : 0.90
            context.stroke(
                arc,
                with: .color((boosterColor ?? BubblePalette.beamCyan).opacity(glow)),
                style: StrokeStyle(lineWidth: max(2.5, screenRadius * 0.18), lineCap: .round)
            )
        }

        // Orbiting Current (12:00) and Next (4:30) bubbles with smooth 0.18s 180° circular arc swap
        let orbitR = cradleR * 0.96
        let topAngle = -Double.pi * 0.5
        let nextAngle = Double.pi * 0.20 // ~4 o'clock on launcher ring
        let topPt = CGPoint(x: origin.x + CGFloat(cos(topAngle)) * orbitR * 0.88, y: origin.y + CGFloat(sin(topAngle)) * orbitR * 0.88)
        let sidePt = CGPoint(x: origin.x + CGFloat(cos(nextAngle)) * orbitR * 1.06, y: origin.y + CGFloat(sin(nextAngle)) * orbitR * 1.06)

        if engine.status == .ready {
            if let boosterColor {
                let corePulse = reduceMotion ? 1.0 : (0.88 + 0.12 * sin(time * 12.0))
                let auraR = screenRadius * 1.35 * CGFloat(corePulse)
                context.fill(
                    Path(ellipseIn: CGRect(x: topPt.x - auraR, y: topPt.y - auraR, width: auraR * 2, height: auraR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [boosterColor.opacity(0.65), boosterColor.opacity(0.18), .clear]),
                        center: topPt,
                        startRadius: screenRadius * 0.35,
                        endRadius: auraR
                    )
                )
            }

            if !reduceMotion && appState.swapAnimElapsed >= 0,
               let oldCurr = appState.swapFromCurrent,
               let oldNext = appState.swapFromNext {
                let p = min(1.0, max(0.0, appState.swapAnimElapsed / appState.swapAnimDuration))
                let eased = p * p * (3.0 - 2.0 * p)
                let a1 = topAngle + (nextAngle - topAngle) * eased
                let a2 = nextAngle + (topAngle + 2.0 * .pi - nextAngle) * eased
                let r1 = orbitR * 0.96
                let pos1 = CGPoint(x: origin.x + CGFloat(cos(a1)) * r1, y: origin.y + CGFloat(sin(a1)) * r1)
                let pos2 = CGPoint(x: origin.x + CGFloat(cos(a2)) * r1, y: origin.y + CGFloat(sin(a2)) * r1)
                BubblePalette.drawBubble(
                    in: &context, kind: oldCurr, center: pos1,
                    radius: screenRadius * CGFloat(1.0 - 0.24 * eased),
                    symbolMode: effectiveSymbolMode, time: time, increaseContrast: increaseContrast, dark: dark
                )
                BubblePalette.drawBubble(
                    in: &context, kind: oldNext, center: pos2,
                    radius: screenRadius * CGFloat(0.76 + 0.24 * eased),
                    symbolMode: effectiveSymbolMode, time: time, increaseContrast: increaseContrast, dark: dark
                )
            } else {
                let reloadFrac: Double = (!reduceMotion && appState.reloadAnimElapsed >= 0)
                    ? min(1.0, appState.reloadAnimElapsed / appState.reloadAnimDuration)
                    : 1.0
                let reloadEase = 1.0 - pow(1.0 - reloadFrac, 3.0)
                let activePos = CGPoint(
                    x: sidePt.x + (topPt.x - sidePt.x) * CGFloat(reloadEase),
                    y: sidePt.y + (topPt.y - sidePt.y) * CGFloat(reloadEase)
                )
                let activeScale = CGFloat(0.76 + 0.24 * reloadEase)

                let activeBubbleKind: BubbleKind = {
                    switch equippedBooster {
                    case .bomb: return .bomb
                    case .rainbow: return .rainbow
                    case .rowLightning: return .lightning
                    default: return engine.currentBubble
                    }
                }()
                BubblePalette.drawBubble(
                    in: &context,
                    kind: activeBubbleKind,
                    center: activePos,
                    radius: screenRadius * activeScale,
                    symbolMode: effectiveSymbolMode,
                    time: time,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
                if let boosterColor {
                    let ringR = screenRadius * 1.04
                    context.stroke(
                        Path(ellipseIn: CGRect(x: activePos.x - ringR, y: activePos.y - ringR, width: ringR * 2, height: ringR * 2)),
                        with: .color(boosterColor.opacity(0.95)),
                        lineWidth: max(2.0, screenRadius * 0.18)
                    )
                }

                // Subtle next bubble preview inside launcher orbit when swap is not animating
                if equippedBooster == nil {
                    let nextScale = CGFloat(0.55 + 0.21 * reloadEase)
                    BubblePalette.drawBubble(
                        in: &context,
                        kind: engine.nextBubble,
                        center: sidePt,
                        radius: screenRadius * nextScale,
                        symbolMode: effectiveSymbolMode,
                        time: time,
                        increaseContrast: increaseContrast,
                        dark: dark
                    )
                }
            }
        }
    }
}

/// Reusable SwiftUI badge for displaying a single glossy bubble outside the Canvas.
struct BubbleBadgeView: View {
    let kind: BubbleKind
    let symbolMode: ColorblindSymbolMode
    let diameter: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private var effectiveMode: ColorblindSymbolMode {
        if differentiateWithoutColor && symbolMode != .highContrast {
            return .highContrast
        }
        return symbolMode
    }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) * 0.45
            BubblePalette.drawBubble(
                in: &context,
                kind: kind,
                center: center,
                radius: radius,
                symbolMode: effectiveMode,
                time: 0,
                increaseContrast: colorSchemeContrast == .increased,
                dark: colorScheme == .dark
            )
        }
        .frame(width: diameter, height: diameter)
    }
}

struct BoardLayout: Equatable {
    let scale: CGFloat
    let boardRect: CGRect
    let bottomReserve: CGFloat

    init(containerSize: CGSize, bottomReserve: CGFloat = 0) {
        let padding: CGFloat = 8
        let usableW = max(120, containerSize.width - padding * 2)
        let usableH = max(180, containerSize.height - padding * 2 - bottomReserve)
        let scaleX = usableW / CGFloat(HexGrid.boardWidth)
        let scaleY = usableH / CGFloat(HexGrid.boardHeight)
        let chosen = min(scaleX, scaleY)
        self.scale = chosen
        self.bottomReserve = bottomReserve
        let w = chosen * CGFloat(HexGrid.boardWidth)
        let h = chosen * CGFloat(HexGrid.boardHeight)
        let availableHeight = containerSize.height - bottomReserve
        self.boardRect = CGRect(
            x: (containerSize.width - w) * 0.5,
            y: (availableHeight - h) * 0.5,
            width: w,
            height: h
        )
    }

    func toScreenPoint(_ point: Point2D, cameraTopRow: Double = 0.0) -> CGPoint {
        CGPoint(
            x: boardRect.minX + CGFloat(point.x) * scale,
            y: boardRect.minY + CGFloat(point.y - cameraTopRow * HexGrid.rowHeight) * scale
        )
    }

    func toScreenY(_ boardY: Double, cameraTopRow: Double = 0.0) -> CGFloat {
        boardRect.minY + CGFloat(boardY - cameraTopRow * HexGrid.rowHeight) * scale
    }

    func toBoardPoint(_ screenPoint: CGPoint) -> Point2D {
        Point2D(
            x: Double((screenPoint.x - boardRect.minX) / scale),
            y: Double((screenPoint.y - boardRect.minY) / scale)
        )
    }
}
