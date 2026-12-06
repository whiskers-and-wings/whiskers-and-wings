import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

/// Tactile Modern Glassy Arcade playfield rendered with SwiftUI Canvas + TimelineView.
struct BubbleCanvasView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let layout = BoardLayout(containerSize: proxy.size)
            TimelineView(.animation(paused: appState.isPaused)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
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

                    // Accessible Next Bubble & Swap control positioned cleanly beside the cannon
                    swapOverlay(layout: layout)
                }
            }
        }
    }

    private func swapOverlay(layout: BoardLayout) -> some View {
        let nextCenter = layout.toScreenPoint(
            Point2D(x: HexGrid.launcherOrigin.x + 6.0, y: HexGrid.launcherOrigin.y - 0.15)
        )
        let bubbleSize = max(32, layout.scale * 2.15)

        return Button {
            appState.swapBubbles()
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
                        .frame(width: bubbleSize + 10, height: bubbleSize + 10)
                    BubbleBadgeView(
                        kind: appState.engine.nextBubble,
                        symbolMode: appState.preferences.colorblindMode,
                        diameter: bubbleSize * 0.78
                    )
                }
                Label("Swap", systemImage: "arrow.left.arrow.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .position(nextCenter)
        .accessibilityLabel("Swap bubble, next is \(appState.engine.nextBubble.accessibilityName)")
        .accessibilityHint("Swaps current and next bubble")
    }

    private func drawScene(
        in context: inout GraphicsContext,
        size: CGSize,
        layout: BoardLayout,
        time: Double
    ) {
        let dark = colorScheme == .dark
        let engine = appState.engine

        // Optional impact / ceiling-drop micro-shake
        let shakeOffset: CGSize
        if appState.shakeTimeRemaining > 0 {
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

        // Frosted glass playfield frame
        context.fill(
            boardPath,
            with: .color(dark ? Color.black.opacity(0.36) : Color.white.opacity(0.68))
        )
        context.stroke(
            boardPath,
            with: .color(dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12)),
            lineWidth: 1.5
        )

        context.drawLayer { layer in
            layer.clip(to: boardPath)

            // Puzzle solid descending ceiling & imminent-drop warning bar
            let ceilingImminent: Bool
            if case .puzzle = engine.mode {
                ceilingImminent = engine.shotsUntilCeilingDrop == 1 && engine.status == .ready
            } else {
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
                    ? [Color(red: 0.22, green: 0.26, blue: 0.34), Color(red: 0.14, green: 0.17, blue: 0.23)]
                    : [Color(red: 0.78, green: 0.83, blue: 0.90), Color(red: 0.66, green: 0.72, blue: 0.80)]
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
                    ? Color.orange.opacity(0.65 + 0.35 * sin(time * 12.0))
                    : (dark ? Color.white.opacity(0.28) : Color.black.opacity(0.22))
                var edge = Path()
                edge.move(to: CGPoint(x: ceilingRect.minX, y: ceilingRect.maxY - 1.5))
                edge.addLine(to: CGPoint(x: ceilingRect.maxX, y: ceilingRect.maxY - 1.5))
                layer.stroke(edge, with: .color(barColor), lineWidth: 3)
            } else if ceilingImminent {
                let barColor = Color.orange.opacity(0.65 + 0.35 * sin(time * 12.0))
                var edge = Path()
                edge.move(to: CGPoint(x: boardRect.minX, y: boardRect.minY + 2.0))
                edge.addLine(to: CGPoint(x: boardRect.maxX, y: boardRect.minY + 2.0))
                layer.stroke(edge, with: .color(barColor), lineWidth: 3.5)
            }

            // Danger line
            let dangerY = layout.toScreenY(HexGrid.dangerLineY)
            var dangerPath = Path()
            dangerPath.move(to: CGPoint(x: boardRect.minX + 10, y: dangerY))
            dangerPath.addLine(to: CGPoint(x: boardRect.maxX - 10, y: dangerY))
            layer.stroke(
                dangerPath,
                with: .color(Color.red.opacity(dark ? 0.55 : 0.42)),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [7, 6])
            )

            // 1-bounce dotted aim guide (hidden when drag is in pull-down cancel zone)
            if engine.status == .ready && !appState.isDragCancelled {
                drawAimGuide(in: &layer, engine: engine, layout: layout, dark: dark)
            }

            let screenRadius = layout.scale * CGFloat(HexGrid.bubbleRadius) * 0.96

            // Subtle board warning shimmer on final shot before ceiling drop
            let shimmerX: CGFloat = ceilingImminent ? CGFloat(sin(time * 28.0)) * 1.4 : 0

            // Settled board bubbles
            for (coord, kind) in engine.grid.cells {
                let pt = layout.toScreenPoint(engine.grid.center(for: coord))
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: kind,
                    center: CGPoint(x: pt.x + shimmerX, y: pt.y),
                    radius: screenRadius,
                    symbolMode: appState.preferences.colorblindMode,
                    time: time
                )
            }

            // Falling detached bubbles
            for falling in appState.fallingBubbles {
                let pt = layout.toScreenPoint(falling.position)
                let fade = max(0, 1.0 - (falling.age / falling.duration) * 0.65)
                layer.opacity = fade
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: falling.kind,
                    center: pt,
                    radius: screenRadius * 0.95,
                    symbolMode: appState.preferences.colorblindMode,
                    time: time
                )
                layer.opacity = 1.0
            }

            // Pop burst rings & glass sparkles
            for burst in appState.popBursts {
                let progress = burst.age / burst.duration
                let center = layout.toScreenPoint(burst.position)
                let ringR = screenRadius * (0.7 + CGFloat(progress) * 1.35)
                let alpha = max(0, 1.0 - progress)
                let ring = Path(ellipseIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
                layer.stroke(ring, with: .color(burst.color.opacity(alpha * 0.9)), lineWidth: max(1.5, 4.0 * CGFloat(alpha)))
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

            // In-flight projectile
            if let projectile = engine.activeProjectile {
                let pt = layout.toScreenPoint(projectile.position)
                BubblePalette.drawBubble(
                    in: &layer,
                    kind: projectile.kind,
                    center: pt,
                    radius: screenRadius,
                    symbolMode: appState.preferences.colorblindMode,
                    time: time
                )
            }

            // Cannon base & barrel
            drawLauncher(in: &layer, engine: engine, layout: layout, screenRadius: screenRadius, dark: dark, time: time)

            // Floating score callouts
            for callout in appState.scoreCallouts {
                let pt = layout.toScreenPoint(callout.position)
                let alpha = max(0, 1.0 - (callout.age / callout.duration))
                let text = Text(callout.text)
                    .font(.system(size: max(13, layout.scale * 0.72), weight: .bold, design: .rounded))
                    .foregroundColor(callout.accent.opacity(alpha))
                layer.draw(text, at: pt, anchor: .center)
            }

            // Cancel zone hint while dragging below cannon
            if appState.isDragCancelled {
                let hintPos = layout.toScreenPoint(Point2D(x: HexGrid.boardWidth * 0.5, y: HexGrid.dangerLineY - 0.9))
                let hint = Text("Release to cancel shot")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(dark ? .white.opacity(0.8) : .black.opacity(0.65))
                layer.draw(hint, at: hintPos, anchor: .center)
            }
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
        let dotSpacing: CGFloat = max(9, layout.scale * 0.62)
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
                let fade = segIndex == 0 ? 0.82 : max(0.28, 0.72 - Double(t) * 0.45)
                let r: CGFloat = max(2.4, layout.scale * 0.16)
                let dotRect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dotRect), with: .color(tint.opacity(fade)))
                context.stroke(Path(ellipseIn: dotRect), with: .color((dark ? Color.white : Color.black).opacity(fade * 0.25)), lineWidth: 0.7)
                dist += dotSpacing
            }
            traveled += length

            // Wall reflection ring
            if segIndex == 0 && guide.bounced {
                let r = max(4.5, layout.scale * 0.28)
                let ring = Path(ellipseIn: CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2))
                context.stroke(ring, with: .color(tint.opacity(0.85)), lineWidth: 2)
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

        // Aim pointer arrow ring
        let pointerDist = screenRadius * 1.65
        let angle = engine.aimAngleRadians
        let tip = CGPoint(
            x: origin.x + CGFloat(cos(angle)) * pointerDist,
            y: origin.y - CGFloat(sin(angle)) * pointerDist
        )
        let perpX = CGFloat(-sin(angle))
        let perpY = CGFloat(-cos(angle))
        let baseCenter = CGPoint(
            x: origin.x + CGFloat(cos(angle)) * (screenRadius * 1.15),
            y: origin.y - CGFloat(sin(angle)) * (screenRadius * 1.15)
        )
        var arrow = Path()
        arrow.move(to: tip)
        arrow.addLine(to: CGPoint(x: baseCenter.x + perpX * screenRadius * 0.34, y: baseCenter.y + perpY * screenRadius * 0.34))
        arrow.addLine(to: CGPoint(x: baseCenter.x - perpX * screenRadius * 0.34, y: baseCenter.y - perpY * screenRadius * 0.34))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(BubblePalette.accentColor(for: engine.currentBubble).opacity(0.92)))

        // Tactile circular cradle
        let cradleR = screenRadius * 1.32
        let cradleRect = CGRect(x: origin.x - cradleR, y: origin.y - cradleR, width: cradleR * 2, height: cradleR * 2)
        context.fill(
            Path(ellipseIn: cradleRect),
            with: .color(dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
        )
        context.stroke(
            Path(ellipseIn: cradleRect),
            with: .color(dark ? Color.white.opacity(0.28) : Color.black.opacity(0.18)),
            lineWidth: 1.5
        )

        // Loaded current bubble
        if engine.status == .ready {
            BubblePalette.drawBubble(
                in: &context,
                kind: engine.currentBubble,
                center: origin,
                radius: screenRadius,
                symbolMode: appState.preferences.colorblindMode,
                time: time
            )
        }
    }
}

/// Reusable SwiftUI badge for displaying a single glossy bubble outside the Canvas (e.g., Next tray, Settings preview).
struct BubbleBadgeView: View {
    let kind: BubbleKind
    let symbolMode: ColorblindSymbolMode
    let diameter: CGFloat

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) * 0.45
            BubblePalette.drawBubble(
                in: &context,
                kind: kind,
                center: center,
                radius: radius,
                symbolMode: symbolMode,
                time: 0
            )
        }
        .frame(width: diameter, height: diameter)
    }
}

private struct BoardLayout {
    let scale: CGFloat
    let boardRect: CGRect

    init(containerSize: CGSize) {
        let padding: CGFloat = 10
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
