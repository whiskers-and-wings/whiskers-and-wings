import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-inspired tactile playfield with living botanical backdrops, animated animal companion
/// (Rusty / Mochi / Pip), 5 floor scoring buckets, combo charge ring + Fireball, and Apple Accessibility.
struct BubbleCanvasView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @GestureState private var isGestureDragging: Bool = false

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
        if appState.isPaused {
            return true
        }
        let hasEffects = appState.hasActiveVisualEffects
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
            let layout = BoardLayout(containerSize: proxy.size)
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
                                appState.updateAim(boardPoint: boardPt, isDragging: true)
                            }
                            .onEnded { value in
                                let boardPt = layout.toBoardPoint(value.location)
                                appState.endAimDrag(boardPoint: boardPt)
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
                .accessibilityAction(named: Text("Activate Fireball")) {
                    appState.activateFireball()
                }

                // Hoisted outside TimelineView so interactive SwiftUI controls don't rebuild at 60Hz (#8)
                // Companion stays perched permanently beside the launcher; Fireball has its own dedicated slot.
                companionOverlay(layout: layout)

                if appState.engine.fireballReady && appState.engine.status == .ready {
                    fireballOverlay(layout: layout)
                }

                swapOverlay(layout: layout)
            }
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
        let remaining = appState.engine.grid.cells.count
        let current = appState.engine.currentBubble.accessibilityName
        let next = appState.engine.nextBubble.accessibilityName
        let dangerText = appState.engine.grid.isInDangerZone() ? ", danger zone active" : ""
        return "Current bubble \(current), next \(next), \(aimAccessibilityDescription), \(remaining) bubbles on board\(dangerText)"
    }

    private func companionScreenPos(layout: BoardLayout) -> CGPoint {
        let base = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x - 8.0, y: HexGrid.launcherOrigin.y - 0.45)
        )
        return CGPoint(
            x: max(layout.boardRect.minX + 24, base.x),
            y: base.y
        )
    }

    private func fireballScreenPos(layout: BoardLayout) -> CGPoint {
        let comp = companionScreenPos(layout: layout)
        let base = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x - 3.3, y: HexGrid.launcherOrigin.y - 1.55)
        )
        let minSeparation: CGFloat = 48 // Guarantees zero overlap between 44x44 hit targets even on narrow screens
        if abs(base.x - comp.x) < minSeparation && abs(base.y - comp.y) < minSeparation {
            return CGPoint(x: base.x, y: comp.y - minSeparation)
        }
        return base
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

    private func fireballOverlay(layout: BoardLayout) -> some View {
        let pos = fireballScreenPos(layout: layout)
        let size = min(max(24, layout.scale * 1.78), 38)

        return Button {
            appState.activateFireball()
        } label: {
            VStack(spacing: 1) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.32))
                        .frame(width: size + 8, height: size + 8)
                    BubbleBadgeView(
                        kind: .fireball,
                        symbolMode: effectiveSymbolMode,
                        diameter: size * 0.84
                    )
                }
                Text("Fireball")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(
                        BubblePalette.highlightTextColor(
                            dark: colorScheme == .dark,
                            increaseContrast: increaseContrast
                        )
                    )
                    .lineLimit(1)
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .position(pos)
        .accessibilityLabel("Activate piercing Fireball")
        .accessibilityHint("Loads a piercing fireball that burns straight to the ceiling")
    }

    private func swapOverlay(layout: BoardLayout) -> some View {
        let nextCenter = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x + 6.2, y: HexGrid.launcherOrigin.y - 0.45)
        )
        let bubbleSize = min(max(26, layout.scale * 1.95), 42)
        let canSwap = appState.engine.status == .ready && appState.engine.currentBubble != .fireball
        let showDoublePeek = appState.engine.companionTrait == .doublePeek

        return HStack(spacing: 6) {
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
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(minWidth: 44, minHeight: 44)
                .opacity(canSwap ? 1.0 : 0.42)
            }
            .buttonStyle(.plain)
            .disabled(!canSwap)
            .accessibilityLabel("Swap bubble, next is \(appState.engine.nextBubble.accessibilityName)")
            .accessibilityHint(canSwap ? "Swaps current and next bubble" : "Unavailable while firing or holding Fireball")

            if showDoublePeek, let upcoming = appState.engine.upcomingBubble {
                VStack(spacing: 1) {
                    BubbleBadgeView(
                        kind: upcoming,
                        symbolMode: effectiveSymbolMode,
                        diameter: bubbleSize * 0.56
                    )
                    Text("Then")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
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
                if case .shotLimit = engine.stageObjective {
                    ceilingImminent = false
                } else {
                    ceilingImminent = engine.shotsUntilCeilingDrop == 1 && engine.status == .ready
                }
            case .endless:
                ceilingImminent = false
            }

            let ceilingBottomY = layout.toScreenY(engine.grid.ceilingY())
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
            let inDanger = engine.grid.isInDangerZone() && engine.status != .won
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

            // 5. 1-bounce dotted aim guide + predicted snap ghost cell (cached across idle frames)
            let liveAimGuide = appState.cachedAimGuide()
            if let guide = liveAimGuide {
                drawAimGuide(in: &layer, guide: guide, engine: engine, layout: layout, screenRadius: screenRadius, dark: dark, time: animTime)
            }

            // Build quick lookup for 1-ring hex neighbor snap ripples
            var rippleOffsets: [HexCoord: CGPoint] = [:]
            if !reduceMotion && !appState.snapRipples.isEmpty {
                for ripple in appState.snapRipples {
                    let p = ripple.age / ripple.duration
                    let amp = CGFloat(sin(p * .pi) * (1.0 - p)) * screenRadius * 0.24
                    let prev = rippleOffsets[ripple.coord] ?? .zero
                    rippleOffsets[ripple.coord] = CGPoint(
                        x: prev.x + CGFloat(ripple.dx) * amp,
                        y: prev.y + CGFloat(ripple.dy) * amp
                    )
                }
            }

            // 6. Settled board bubbles (with snap ripples, match-ready glow, lantern halos, and imminent danger tremor)
            let shimmerX: CGFloat = (!reduceMotion && ceilingImminent) ? CGFloat(sin(time * 28.0)) * 1.4 : 0
            let previewMatches = liveAimGuide?.predictedMatchCoords ?? []
            let lanternCoords = engine.remainingLanternCoords
            let previewPulse = reduceMotion ? 0.78 : (0.55 + 0.45 * sin(time * 8.0))
            let lanternPulse = reduceMotion ? 0.85 : (0.68 + 0.32 * sin(time * 5.2))
            for (coord, kind) in engine.grid.cells {
                let pt = layout.toScreenPoint(engine.grid.center(for: coord))
                let visualRow = coord.row + engine.grid.ceilingDropOffset
                let dangerTremor: CGFloat = (!reduceMotion && inDanger && visualRow >= HexGrid.dangerRow - 2)
                    ? CGFloat(sin(time * 36.0 + Double(coord.col))) * 1.1
                    : 0
                let ripple = rippleOffsets[coord] ?? .zero
                let drawCenter = CGPoint(
                    x: pt.x + shimmerX + dangerTremor + ripple.x,
                    y: pt.y + ripple.y
                )

                if previewMatches.contains(coord) {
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

            // 7. Horizontal Lightning Beams (#6)
            for beam in appState.lightningBeams {
                let alpha = max(0, 1.0 - (beam.age / beam.duration))
                let y = layout.toScreenY(beam.boardY)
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

            // 8. Falling detached bubbles dropping into floor buckets
            for falling in appState.fallingBubbles {
                let pt = layout.toScreenPoint(falling.position)
                let fade = falling.landedInBucket ? max(0, 1.0 - (falling.position.y - HexGrid.bucketTopY) * 0.65) : 1.0
                layer.opacity = fade
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: falling.kind,
                    center: pt,
                    radius: screenRadius * 0.94,
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
                layer.opacity = 1.0
            }

            // 9. Pop burst rings & botanical petal sparkles
            for burst in appState.popBursts {
                let progress = burst.age / burst.duration
                let center = layout.toScreenPoint(burst.position)
                let ringR = screenRadius * (0.72 + CGFloat(progress) * (reduceMotion ? 0.45 : 1.42))
                let alpha = max(0, 1.0 - progress)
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

            // 10. In-flight projectile (with blazing comet trail for Fireball)
            if let projectile = engine.activeProjectile {
                let pt = layout.toScreenPoint(projectile.position)
                if projectile.kind == .fireball && !reduceMotion {
                    let speed = max(1.0, hypot(projectile.velocity.dx, projectile.velocity.dy))
                    let nx = projectile.velocity.dx / speed
                    let ny = projectile.velocity.dy / speed
                    for tail in 1...5 {
                        let offset = Double(tail) * 0.55
                        let tp = layout.toScreenPoint(Point2D(x: projectile.position.x - nx * offset, y: projectile.position.y - ny * offset))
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

            // 12. Launcher cradle + Combo Charge Ring (#5)
            drawLauncher(in: &layer, engine: engine, layout: layout, screenRadius: screenRadius, dark: dark, time: animTime)

            // 13. Victory celebration confetti rain (#11)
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
            }

            // 14. Floating score callouts
            for callout in appState.scoreCallouts {
                let pt = layout.toScreenPoint(callout.position)
                let alpha = max(0, 1.0 - (callout.age / callout.duration))
                let text = Text(callout.text)
                    .font(.system(size: max(12, layout.scale * 0.85), weight: .bold, design: .rounded))
                    .foregroundColor(callout.accent.opacity(alpha))
                layer.draw(text, at: pt, anchor: .center)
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
            let label = Text("\(displayBucketVal)")
                .font(.system(size: max(10, min(13, layout.scale * 0.72)), weight: .bold, design: .rounded))
                .foregroundColor(
                    flashIntensity > 0.2
                        ? (dark ? .white : .black)
                        : baseColors[i].opacity(dark ? 0.96 : 0.92)
                )
            context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY + 0.5), anchor: .center)
        }
    }

    private func drawAimGuide(
        in context: inout GraphicsContext,
        guide: AimGuide,
        engine: GameEngine,
        layout: BoardLayout,
        screenRadius: CGFloat,
        dark: Bool,
        time: Double
    ) {
        guard guide.points.count >= 2 else { return }
        let tint = BubblePalette.accentColor(for: engine.currentBubble)
        let dotSpacing: CGFloat = max(8, layout.scale * 0.65)
        var traveled: CGFloat = 0

        for segIndex in 0..<(guide.points.count - 1) {
            let a = layout.toScreenPoint(guide.points[segIndex])
            let b = layout.toScreenPoint(guide.points[segIndex + 1])
            let dx = b.x - a.x
            let dy = b.y - a.y
            let length = hypot(dx, dy)
            guard length > 1 else { continue }

            var dist = dotSpacing - traveled.truncatingRemainder(dividingBy: dotSpacing)
            while dist < length {
                let t = dist / length
                let pt = CGPoint(x: a.x + dx * t, y: a.y + dy * t)
                let fade = segIndex == 0 ? 0.86 : max(0.32, 0.74 - Double(t) * 0.42)
                let r: CGFloat = max(2.2, layout.scale * (increaseContrast ? 0.20 : 0.17))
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

            if segIndex == 0 && guide.bounced {
                let r = max(4.2, layout.scale * 0.28)
                let ring = Path(ellipseIn: CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2))
                context.stroke(ring, with: .color(tint.opacity(0.88)), lineWidth: 2)
            }
        }

        // Predicted landing hex ghost cell
        if let snapCoord = guide.predictedSnapCoord {
            let snapPt = layout.toScreenPoint(engine.grid.center(for: snapCoord))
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
        let origin = layout.toScreenPoint(HexGrid.launcherOrigin)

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
        context.fill(arrow, with: .color(BubblePalette.accentColor(for: engine.currentBubble).opacity(0.92)))

        let cradleR = screenRadius * 1.36
        let cradleRect = CGRect(x: origin.x - cradleR, y: origin.y - cradleR, width: cradleR * 2, height: cradleR * 2)
        context.fill(
            Path(ellipseIn: cradleRect),
            with: .color(dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
        )
        context.stroke(
            Path(ellipseIn: cradleRect),
            with: .color(dark ? Color.white.opacity(increaseContrast ? 0.55 : 0.24) : Color.black.opacity(increaseContrast ? 0.45 : 0.16)),
            lineWidth: increaseContrast ? 2.0 : 1.5
        )

        let chargeFraction = Double(engine.comboCharge) / Double(max(1, engine.fireballChargeThreshold))
        if chargeFraction > 0 || engine.currentBubble == .fireball {
            let fillFrac = engine.currentBubble == .fireball ? 1.0 : chargeFraction
            var arc = Path()
            let start = Angle.degrees(-90)
            let end = Angle.degrees(-90 + 360.0 * fillFrac)
            arc.addArc(center: origin, radius: cradleR + 2.5, startAngle: start, endAngle: end, clockwise: false)
            let glow = (engine.fireballReady || engine.currentBubble == .fireball)
                ? (reduceMotion ? 0.95 : (0.70 + 0.30 * sin(time * 10.0)))
                : 0.90
            context.stroke(
                arc,
                with: .color(Color.orange.opacity(glow)),
                style: StrokeStyle(lineWidth: max(2.5, screenRadius * 0.18), lineCap: .round)
            )
        }

        if engine.status == .ready {
            BubblePalette.drawBubble(
                in: &context,
                kind: engine.currentBubble,
                center: origin,
                radius: screenRadius,
                symbolMode: effectiveSymbolMode,
                time: time,
                increaseContrast: increaseContrast,
                dark: dark
            )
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

private struct BoardLayout {
    let scale: CGFloat
    let boardRect: CGRect

    init(containerSize: CGSize) {
        let padding: CGFloat = 8
        let usableW = max(120, containerSize.width - padding * 2)
        let usableH = max(180, containerSize.height - padding * 2)
        let scaleX = usableW / CGFloat(HexGrid.boardWidth)
        let scaleY = usableH / CGFloat(HexGrid.boardHeight)
        let chosen = min(scaleX, scaleY)
        self.scale = chosen
        let w = chosen * CGFloat(HexGrid.boardWidth)
        let h = chosen * CGFloat(HexGrid.boardHeight)
        self.boardRect = CGRect(
            x: (containerSize.width - w) * 0.5,
            y: (containerSize.height - h) * 0.5,
            width: w,
            height: h
        )
    }

    func toScreenPoint(_ point: Point2D) -> CGPoint {
        CGPoint(
            x: boardRect.minX + CGFloat(point.x) * scale,
            y: boardRect.minY + CGFloat(point.y) * scale
        )
    }

    func toScreenY(_ boardY: Double) -> CGFloat {
        boardRect.minY + CGFloat(boardY) * scale
    }

    func toBoardPoint(_ screenPoint: CGPoint) -> Point2D {
        Point2D(
            x: Double((screenPoint.x - boardRect.minX) / scale),
            y: Double((screenPoint.y - boardRect.minY) / scale)
        )
    }
}
