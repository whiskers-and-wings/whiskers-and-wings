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

    private var effectiveSymbolMode: ColorblindSymbolMode {
        if differentiateWithoutColor && appState.preferences.colorblindMode != .highContrast {
            return .highContrast
        }
        return appState.preferences.colorblindMode
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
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

                TimelineView(.animation(paused: appState.isPaused)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in
                        drawScene(in: &context, size: size, layout: layout, time: time)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let boardPt = layout.toBoardPoint(value.location)
                                appState.updateAim(boardPoint: boardPt, isDragging: true)
                            }
                            .onEnded { value in
                                let boardPt = layout.toBoardPoint(value.location)
                                appState.endAimDrag(boardPoint: boardPt)
                            }
                    )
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
                .accessibilityHint("Swipe up or down to adjust aim angle. Double-tap to fire.")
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
                if appState.engine.fireballReady && appState.engine.status == .ready {
                    fireballOverlay(layout: layout)
                } else {
                    companionOverlay(layout: layout)
                }

                swapOverlay(layout: layout)
            }
        }
    }

    private var playfieldAccessibilityLabel: String {
        let world = appState.engine.worldTheme
        return "Whiskers and Wings playfield in \(world.title) with \(world.companionName) the \(world.companionSpecies)"
    }

    private var playfieldAccessibilityValue: String {
        let deg = Int((appState.engine.aimAngleRadians * 180.0 / .pi).rounded())
        let remaining = appState.engine.grid.cells.count
        let current = appState.engine.currentBubble.accessibilityName
        let next = appState.engine.nextBubble.accessibilityName
        let dangerText = appState.engine.grid.isInDangerZone() ? ", danger zone active" : ""
        return "Current bubble \(current), next \(next), aim \(deg) degrees, \(remaining) bubbles on board\(dangerText)"
    }

    private func companionOverlay(layout: BoardLayout) -> some View {
        let pos = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x - 6.3, y: HexGrid.launcherOrigin.y - 0.55)
        )
        let avatarSize = min(max(34, layout.scale * 2.55), 54)
        let world = appState.engine.worldTheme
        let mood = appState.companionMood
        let ringColor: Color = {
            switch mood {
            case .celebrate, .victory: return Color.orange
            case .danger: return Color.red
            case .swap: return BubblePalette.worldAccent(for: world)
            case .idle, .aiming: return BubblePalette.worldAccent(for: world).opacity(0.65)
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

        return Button {
            appState.pokeCompanion()
        } label: {
            ZStack(alignment: .topTrailing) {
                if let custom = ArtAssets.image(named: world.companionAssetName) {
                    custom
                        .resizable()
                        .scaledToFill()
                        .frame(width: avatarSize, height: avatarSize)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(ringColor, lineWidth: mood == .idle || mood == .aiming ? 1.6 : 2.6)
                        )
                        .scaleEffect(scale)
                        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55), value: mood)
                } else {
                    Color.clear
                        .frame(width: max(44, avatarSize), height: max(44, avatarSize))
                }

                if let emoteBadge, ArtAssets.image(named: world.companionAssetName) != nil {
                    Text(emoteBadge)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(ringColor, in: Capsule())
                        .offset(x: 4, y: -4)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .position(pos)
        .accessibilityLabel("\(world.companionName) the \(world.companionSpecies)")
        .accessibilityHint("Tap for an encouraging emote")
    }

    private func fireballOverlay(layout: BoardLayout) -> some View {
        let pos = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x - 6.2, y: HexGrid.launcherOrigin.y - 0.45)
        )
        let size = min(max(26, layout.scale * 1.95), 42)

        return Button {
            appState.activateFireball()
        } label: {
            VStack(spacing: 1) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.30))
                        .frame(width: size + 8, height: size + 8)
                    BubbleBadgeView(
                        kind: .fireball,
                        symbolMode: effectiveSymbolMode,
                        diameter: size * 0.84
                    )
                }
                Text("Fireball")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.orange)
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

        return Button {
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
        .position(nextCenter)
        .accessibilityLabel("Swap bubble, next is \(appState.engine.nextBubble.accessibilityName)")
        .accessibilityHint(canSwap ? "Swaps current and next bubble" : "Unavailable while firing or holding Fireball")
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

            // 2. Puzzle / Daily solid descending ceiling & imminent-drop warning bar
            let ceilingImminent: Bool
            switch engine.mode {
            case .puzzle, .daily:
                ceilingImminent = engine.shotsUntilCeilingDrop == 1 && engine.status == .ready
            case .endless:
                ceilingImminent = false
            }

            let ceilingBottomY = layout.toScreenY(engine.grid.ceilingY())
            if ceilingBottomY > boardRect.minY {
                let ceilingRect = CGRect(
                    x: boardRect.minX,
                    y: boardRect.minY,
                    width: boardRect.width,
                    height: ceilingBottomY - boardRect.minY
                )
                let ceilingGrad = Gradient(colors: dark
                    ? [Color(red: 0.20, green: 0.24, blue: 0.22), Color(red: 0.13, green: 0.16, blue: 0.15)]
                    : [Color(red: 0.84, green: 0.81, blue: 0.74), Color(red: 0.74, green: 0.70, blue: 0.62)]
                )
                layer.fill(
                    Path(ceilingRect),
                    with: .linearGradient(
                        ceilingGrad,
                        startPoint: CGPoint(x: ceilingRect.minX, y: ceilingRect.minY),
                        endPoint: CGPoint(x: ceilingRect.minX, y: ceilingRect.maxY)
                    )
                )
                let barColor = ceilingImminent
                    ? Color.orange.opacity(reduceMotion ? 0.90 : (0.65 + 0.35 * sin(time * 12.0)))
                    : (dark ? Color.white.opacity(0.28) : Color.black.opacity(0.24))
                var edge = Path()
                edge.move(to: CGPoint(x: ceilingRect.minX, y: ceilingRect.maxY - 1.5))
                edge.addLine(to: CGPoint(x: ceilingRect.maxX, y: ceilingRect.maxY - 1.5))
                layer.stroke(edge, with: .color(barColor), lineWidth: 3)
            } else if ceilingImminent {
                let barColor = Color.orange.opacity(reduceMotion ? 0.90 : (0.65 + 0.35 * sin(time * 12.0)))
                var edge = Path()
                edge.move(to: CGPoint(x: boardRect.minX, y: boardRect.minY + 2.0))
                edge.addLine(to: CGPoint(x: boardRect.maxX, y: boardRect.minY + 2.0))
                layer.stroke(edge, with: .color(barColor), lineWidth: 3.5)
            }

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

            // 4. Floor Scoring Buckets (#2)
            drawFloorBuckets(in: &layer, layout: layout, dark: dark)

            // 5. 1-bounce dotted aim guide
            if engine.status == .ready && !appState.isDragCancelled {
                drawAimGuide(in: &layer, engine: engine, layout: layout, dark: dark)
            }

            let screenRadius = layout.scale * CGFloat(HexGrid.bubbleRadius) * 0.96

            // 6. Settled board bubbles (with imminent ceiling / danger-zone micro-tremor)
            let shimmerX: CGFloat = (!reduceMotion && ceilingImminent) ? CGFloat(sin(time * 28.0)) * 1.4 : 0
            for (coord, kind) in engine.grid.cells {
                let pt = layout.toScreenPoint(engine.grid.center(for: coord))
                let visualRow = coord.row + engine.grid.ceilingDropOffset
                let dangerTremor: CGFloat = (!reduceMotion && inDanger && visualRow >= HexGrid.dangerRow - 2)
                    ? CGFloat(sin(time * 36.0 + Double(coord.col))) * 1.1
                    : 0
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: kind,
                    center: CGPoint(x: pt.x + shimmerX + dangerTremor, y: pt.y),
                    radius: screenRadius,
                    symbolMode: effectiveSymbolMode,
                    time: animTime,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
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

            // 9. Pop burst rings & glass sparkles
            for burst in appState.popBursts {
                let progress = burst.age / burst.duration
                let center = layout.toScreenPoint(burst.position)
                let ringR = screenRadius * (0.7 + CGFloat(progress) * (reduceMotion ? 0.45 : 1.35))
                let alpha = max(0, 1.0 - progress)
                let ring = Path(ellipseIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
                layer.stroke(ring, with: .color(burst.color.opacity(alpha * 0.9)), lineWidth: max(1.5, 4.0 * CGFloat(alpha)))
                if !reduceMotion {
                    for i in 0..<6 {
                        let angle = Double(i) * (.pi / 3.0) + progress * 0.5
                        let dist = screenRadius * (0.4 + CGFloat(progress) * 1.55)
                        let sp = CGPoint(x: center.x + CGFloat(cos(angle)) * dist, y: center.y + CGFloat(sin(angle)) * dist)
                        let dotR = max(1.5, screenRadius * 0.16 * CGFloat(alpha))
                        layer.fill(
                            Path(ellipseIn: CGRect(x: sp.x - dotR, y: sp.y - dotR, width: dotR * 2, height: dotR * 2)),
                            with: .color(burst.color.opacity(alpha))
                        )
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

            // 11. Live animated Animal Companion beside the launcher (when Fireball isn't occupying that perch & no PNG override)
            if !(engine.fireballReady && engine.status == .ready) && ArtAssets.image(named: engine.worldTheme.companionAssetName) == nil {
                let companionPos = layout.toScreenPoint(
                    Point2D(x: HexGrid.launcherOrigin.x - 6.3, y: HexGrid.launcherOrigin.y - 0.55)
                )
                let companionSize = min(max(34, layout.scale * 2.55), 54)
                WingspanArtwork.drawCompanion(
                    in: &layer,
                    world: engine.worldTheme,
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

    private func drawFloorBuckets(in context: inout GraphicsContext, layout: BoardLayout, dark: Bool) {
        let bucketTop = layout.toScreenY(HexGrid.bucketTopY)
        let bucketBottom = layout.boardRect.maxY
        let bucketHeight = max(14, bucketBottom - bucketTop)
        let bucketWidth = layout.boardRect.width / CGFloat(HexGrid.bucketCount)

        let baseColors: [Color] = [
            Color(red: 0.16, green: 0.64, blue: 0.44),
            Color(red: 0.20, green: 0.52, blue: 0.84),
            Color(red: 0.88, green: 0.60, blue: 0.12),
            Color(red: 0.20, green: 0.52, blue: 0.84),
            Color(red: 0.16, green: 0.64, blue: 0.44),
        ]

        for i in 0..<HexGrid.bucketCount {
            let x = layout.boardRect.minX + CGFloat(i) * bucketWidth
            let rect = CGRect(x: x + 1, y: bucketTop, width: bucketWidth - 2, height: bucketHeight)
            let flashIntensity = appState.bucketFlashes
                .filter { $0.bucketIndex == i }
                .map { max(0.0, 1.0 - $0.age / $0.duration) }
                .max() ?? 0.0

            let fillOpacity = (dark ? 0.20 : 0.16) + 0.48 * flashIntensity
            context.fill(Path(rect), with: .color(baseColors[i].opacity(fillOpacity)))

            var lip = Path()
            lip.move(to: CGPoint(x: rect.minX + 2, y: rect.minY + 1))
            lip.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.minY + 1))
            context.stroke(lip, with: .color(baseColors[i].opacity(0.50 + 0.50 * flashIntensity)), lineWidth: increaseContrast ? 2.6 : 2.0)

            if i > 0 {
                var peg = Path()
                peg.move(to: CGPoint(x: x, y: bucketTop - 2))
                peg.addLine(to: CGPoint(x: x, y: bucketBottom))
                context.stroke(peg, with: .color((dark ? Color.white : Color.black).opacity(increaseContrast ? 0.45 : 0.18)), lineWidth: 1.4)
            }

            let label = Text("\(HexGrid.bucketValues[i])")
                .font(.system(size: max(10, min(13, layout.scale * 0.72)), weight: .bold, design: .rounded))
                .foregroundColor(
                    flashIntensity > 0.2
                        ? (dark ? .white : .black)
                        : baseColors[i].opacity(dark ? 0.95 : 0.90)
                )
            context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
        }
    }

    private func drawAimGuide(
        in context: inout GraphicsContext,
        engine: GameEngine,
        layout: BoardLayout,
        dark: Bool
    ) {
        let guide = engine.aimGuide()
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

        let chargeFraction = Double(engine.comboCharge) / Double(GameEngine.comboChargeThreshold)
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
