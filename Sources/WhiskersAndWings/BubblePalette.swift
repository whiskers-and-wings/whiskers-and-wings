import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Tactile Modern Glassy Arcade color system, living world backdrops, and bubble renderer for Light & Dark modes.
enum BubblePalette {
    static let beamCyan = Color(red: 0.16, green: 0.88, blue: 1.00)
    static let superBeamGold = Color(red: 1.00, green: 0.82, blue: 0.24)

    struct SphereColors {
        let light: Color
        let core: Color
        let deep: Color
        let glow: Color
    }

    static func sphereColors(for color: BubbleColor) -> SphereColors {
        switch color {
        case .red: // Botanical Rose-Berry Ruby
            return SphereColors(
                light: Color(red: 1.00, green: 0.56, blue: 0.58),
                core: Color(red: 0.85, green: 0.21, blue: 0.29),
                deep: Color(red: 0.48, green: 0.07, blue: 0.14),
                glow: Color(red: 0.96, green: 0.36, blue: 0.42)
            )
        case .blue: // Kingfisher River Sapphire
            return SphereColors(
                light: Color(red: 0.52, green: 0.84, blue: 0.98),
                core: Color(red: 0.14, green: 0.50, blue: 0.86),
                deep: Color(red: 0.06, green: 0.23, blue: 0.49),
                glow: Color(red: 0.28, green: 0.68, blue: 0.95)
            )
        case .green: // Bamboo Moss Emerald
            return SphereColors(
                light: Color(red: 0.56, green: 0.92, blue: 0.68),
                core: Color(red: 0.16, green: 0.66, blue: 0.39),
                deep: Color(red: 0.06, green: 0.34, blue: 0.19),
                glow: Color(red: 0.30, green: 0.82, blue: 0.52)
            )
        case .yellow: // Wildflower Honey Amber
            return SphereColors(
                light: Color(red: 1.00, green: 0.93, blue: 0.54),
                core: Color(red: 0.93, green: 0.69, blue: 0.12),
                deep: Color(red: 0.57, green: 0.36, blue: 0.04),
                glow: Color(red: 0.98, green: 0.81, blue: 0.24)
            )
        case .purple: // Wisteria Plum Amethyst
            return SphereColors(
                light: Color(red: 0.85, green: 0.66, blue: 0.98),
                core: Color(red: 0.54, green: 0.28, blue: 0.80),
                deep: Color(red: 0.27, green: 0.10, blue: 0.48),
                glow: Color(red: 0.70, green: 0.44, blue: 0.94)
            )
        case .orange: // Red-Panda Russet Coral
            return SphereColors(
                light: Color(red: 1.00, green: 0.74, blue: 0.46),
                core: Color(red: 0.90, green: 0.44, blue: 0.14),
                deep: Color(red: 0.54, green: 0.20, blue: 0.05),
                glow: Color(red: 0.98, green: 0.58, blue: 0.24)
            )
        }
    }

    static func accentColor(for kind: BubbleKind) -> Color {
        switch kind {
        case let .color(c), let .ice(c), let .chameleon(c, _), let .ghost(c, _), let .duo(c, _), let .paint(c), let .plusMoves(c, _), let .minusMoves(c, _):
            return sphereColors(for: c).core
        case .stone: return Color(red: 0.48, green: 0.53, blue: 0.60)
        case .rainbow: return Color(red: 0.85, green: 0.42, blue: 0.98)
        case .bomb: return Color(red: 0.98, green: 0.42, blue: 0.18)
        case .lightning: return Color(red: 0.20, green: 0.88, blue: 1.00)
        case .fireball: return Color(red: 1.00, green: 0.52, blue: 0.10)
        case .wood: return Color(red: 0.62, green: 0.40, blue: 0.22)
        case .cloud: return Color(red: 0.82, green: 0.90, blue: 0.96)
        case .blackHole: return Color(red: 0.24, green: 0.16, blue: 0.42)
        }
    }

    static func worldBackdropColors(for world: WorldTheme, dark: Bool) -> [Color] {
        switch (world, dark) {
        case (.redPandaGrove, false):
            // Wingspan archival warm cream & mossy bamboo sage
            return [Color(red: 0.97, green: 0.95, blue: 0.89), Color(red: 0.88, green: 0.93, blue: 0.86)]
        case (.redPandaGrove, true):
            // Deep misty Himalayan bamboo forest
            return [Color(red: 0.08, green: 0.14, blue: 0.11), Color(red: 0.05, green: 0.09, blue: 0.08)]
        case (.sunlitCatLoft, false):
            // Warm sunlit parchment-apricot & botanical conservatory cream
            return [Color(red: 0.99, green: 0.95, blue: 0.88), Color(red: 0.95, green: 0.89, blue: 0.83)]
        case (.sunlitCatLoft, true):
            // Cozy twilight conservatory amber-plum
            return [Color(red: 0.15, green: 0.11, blue: 0.13), Color(red: 0.09, green: 0.07, blue: 0.09)]
        case (.songbirdCanopy, false):
            // Airy spring blossom parchment & dawn sky watercolor
            return [Color(red: 0.96, green: 0.96, blue: 0.92), Color(red: 0.87, green: 0.93, blue: 0.97)]
        case (.songbirdCanopy, true):
            // Starlit dawn songbird canopy indigo
            return [Color(red: 0.07, green: 0.10, blue: 0.18), Color(red: 0.04, green: 0.06, blue: 0.12)]
        }
    }

    static func worldAccent(for world: WorldTheme) -> Color {
        switch world {
        case .redPandaGrove: return Color(red: 0.78, green: 0.34, blue: 0.16)
        case .sunlitCatLoft: return Color(red: 0.84, green: 0.48, blue: 0.18)
        case .songbirdCanopy: return Color(red: 0.20, green: 0.54, blue: 0.78)
        }
    }

    /// Contrast-checked world accent for small text on cream (Light) or dark card surfaces (Dark),
    /// passing WCAG AA (>=4.5:1) by default and strengthening to >=7:1 when Increase Contrast is enabled.
    static func worldTextAccent(for world: WorldTheme, dark: Bool, increaseContrast: Bool = false) -> Color {
        switch (world, dark, increaseContrast) {
        case (.redPandaGrove, false, false): return Color(red: 0.64, green: 0.23, blue: 0.09)
        case (.redPandaGrove, false, true):  return Color(red: 0.50, green: 0.15, blue: 0.04)
        case (.redPandaGrove, true, false):  return Color(red: 0.96, green: 0.58, blue: 0.40)
        case (.redPandaGrove, true, true):   return Color(red: 1.00, green: 0.74, blue: 0.58)

        case (.sunlitCatLoft, false, false): return Color(red: 0.62, green: 0.30, blue: 0.05)
        case (.sunlitCatLoft, false, true):  return Color(red: 0.48, green: 0.21, blue: 0.02)
        case (.sunlitCatLoft, true, false):  return Color(red: 0.98, green: 0.68, blue: 0.34)
        case (.sunlitCatLoft, true, true):   return Color(red: 1.00, green: 0.80, blue: 0.50)

        case (.songbirdCanopy, false, false): return Color(red: 0.09, green: 0.37, blue: 0.58)
        case (.songbirdCanopy, false, true):  return Color(red: 0.04, green: 0.28, blue: 0.46)
        case (.songbirdCanopy, true, false):  return Color(red: 0.50, green: 0.80, blue: 0.98)
        case (.songbirdCanopy, true, true):   return Color(red: 0.68, green: 0.89, blue: 1.00)
        }
    }

    /// Contrast-checked solid fill for prominent buttons with white foreground text (>=5.9:1, >=9:1 in Increase Contrast).
    static func worldButtonFill(for world: WorldTheme, increaseContrast: Bool = false) -> Color {
        switch (world, increaseContrast) {
        case (.redPandaGrove, false): return Color(red: 0.64, green: 0.23, blue: 0.09)
        case (.redPandaGrove, true):  return Color(red: 0.50, green: 0.15, blue: 0.04)
        case (.sunlitCatLoft, false): return Color(red: 0.62, green: 0.30, blue: 0.05)
        case (.sunlitCatLoft, true):  return Color(red: 0.48, green: 0.21, blue: 0.02)
        case (.songbirdCanopy, false): return Color(red: 0.09, green: 0.37, blue: 0.58)
        case (.songbirdCanopy, true):  return Color(red: 0.04, green: 0.28, blue: 0.46)
        }
    }

    /// Contrast-checked amber/orange highlight for urgent HUD text, streaks, and badges (>=5.1:1 on cream/dark).
    static func highlightTextColor(dark: Bool, increaseContrast: Bool = false) -> Color {
        switch (dark, increaseContrast) {
        case (false, false): return Color(red: 0.66, green: 0.30, blue: 0.02)
        case (false, true):  return Color(red: 0.50, green: 0.20, blue: 0.00)
        case (true, false):  return Color(red: 1.00, green: 0.70, blue: 0.28)
        case (true, true):   return Color(red: 1.00, green: 0.82, blue: 0.46)
        }
    }

    /// Contrast-checked amber/orange fill for buttons with white foreground text (>=5.6:1, >=8.8:1 in Increase Contrast).
    static func highlightButtonFill(increaseContrast: Bool = false) -> Color {
        increaseContrast
            ? Color(red: 0.50, green: 0.20, blue: 0.00)
            : Color(red: 0.66, green: 0.30, blue: 0.02)
    }

    /// Contrast-checked botanical green for status text on cream/dark cards.
    static func statusPositiveTextColor(dark: Bool, increaseContrast: Bool = false) -> Color {
        switch (dark, increaseContrast) {
        case (false, false): return Color(red: 0.10, green: 0.48, blue: 0.22)
        case (false, true):  return Color(red: 0.05, green: 0.36, blue: 0.14)
        case (true, false):  return Color(red: 0.44, green: 0.88, blue: 0.58)
        case (true, true):   return Color(red: 0.62, green: 0.96, blue: 0.72)
        }
    }

    /// Subtle animated Wingspan-inspired botanical backdrop drawn inside the playfield.
    static func drawLivingWorldBackdrop(
        in context: inout GraphicsContext,
        rect: CGRect,
        world: WorldTheme,
        dark: Bool,
        time: Double,
        reduceMotion: Bool = false
    ) {
        WingspanArtwork.drawHabitatBackdrop(
            in: &context,
            rect: rect,
            world: world,
            dark: dark,
            time: time,
            reduceMotion: reduceMotion
        )
    }

    static func drawBubble(
        in context: inout GraphicsContext,
        kind: BubbleKind,
        center: CGPoint,
        radius: CGFloat,
        symbolMode: ColorblindSymbolMode,
        time: Double,
        increaseContrast: Bool = false,
        dark: Bool = false
    ) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let circle = Path(ellipseIn: rect)

        // Subtle contact drop shadow
        let shadowRect = rect.offsetBy(dx: 0, dy: radius * 0.10)
        context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.22)))

        switch kind {
        case let .color(color):
            drawColoredSphere(
                in: &context,
                color: color,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: symbolMode,
                increaseContrast: increaseContrast,
                dark: dark
            )

        case let .ice(color):
            // Colored core inside a translucent crystalline frost shell
            drawColoredSphere(
                in: &context,
                color: color,
                center: center,
                radius: radius * 0.90,
                circle: Path(ellipseIn: rect.insetBy(dx: radius * 0.10, dy: radius * 0.10)),
                symbolMode: symbolMode,
                increaseContrast: increaseContrast,
                dark: dark
            )
            let frostGrad = Gradient(colors: [
                Color.white.opacity(0.62),
                Color(red: 0.72, green: 0.92, blue: 1.00).opacity(0.38),
                Color(red: 0.46, green: 0.78, blue: 0.98).opacity(0.55),
            ])
            context.fill(
                circle,
                with: .linearGradient(
                    frostGrad,
                    startPoint: CGPoint(x: rect.minX, y: rect.minY),
                    endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                )
            )
            // Crisp faceted frost hexagon overlay
            var hex = Path()
            for i in 0..<6 {
                let a = Double(i) * (.pi / 3.0) - .pi / 6.0
                let pt = CGPoint(x: center.x + CGFloat(cos(a)) * radius * 0.86, y: center.y + CGFloat(sin(a)) * radius * 0.86)
                if i == 0 { hex.move(to: pt) } else { hex.addLine(to: pt) }
            }
            hex.closeSubpath()
            context.stroke(hex, with: .color(.white.opacity(0.85)), lineWidth: max(1.3, radius * 0.11))
            context.stroke(circle, with: .color(Color(red: 0.78, green: 0.96, blue: 1.0).opacity(0.92)), lineWidth: max(1.5, radius * 0.12))

        case .lightning:
            let pulse = 0.75 + 0.25 * sin(time * 10.0)
            let grad = Gradient(stops: [
                .init(color: Color(red: 0.72, green: 0.97, blue: 1.00), location: 0.0),
                .init(color: Color(red: 0.14, green: 0.62, blue: 0.98), location: 0.52),
                .init(color: Color(red: 0.14, green: 0.18, blue: 0.58), location: 1.0),
            ])
            context.fill(
                circle,
                with: .radialGradient(grad, center: CGPoint(x: center.x - radius * 0.22, y: center.y - radius * 0.22), startRadius: radius * 0.08, endRadius: radius * 1.1)
            )
            context.stroke(circle, with: .color(Color.cyan.opacity(pulse)), lineWidth: max(1.6, radius * 0.13))
            // Crisp jagged lightning bolt glyph
            var bolt = Path()
            bolt.move(to: CGPoint(x: center.x + radius * 0.12, y: center.y - radius * 0.56))
            bolt.addLine(to: CGPoint(x: center.x - radius * 0.28, y: center.y + radius * 0.04))
            bolt.addLine(to: CGPoint(x: center.x + radius * 0.04, y: center.y + radius * 0.04))
            bolt.addLine(to: CGPoint(x: center.x - radius * 0.12, y: center.y + radius * 0.56))
            bolt.addLine(to: CGPoint(x: center.x + radius * 0.30, y: center.y - radius * 0.06))
            bolt.addLine(to: CGPoint(x: center.x - radius * 0.02, y: center.y - radius * 0.06))
            bolt.closeSubpath()
            context.fill(bolt, with: .color(Color(red: 1.0, green: 0.97, blue: 0.62)))

        case let .chameleon(active, alternate):
            drawColoredSphere(
                in: &context,
                color: active,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: symbolMode,
                increaseContrast: increaseContrast,
                dark: dark
            )
            // Glowing outer shift-ring tinted with the next color so players can plan 1 shot ahead
            let nextColor = sphereColors(for: alternate).light
            let shimmer = Angle(radians: time * 2.2)
            let ringGrad = Gradient(colors: [nextColor, nextColor.opacity(0.18), nextColor])
            context.stroke(
                circle,
                with: .conicGradient(ringGrad, center: center, angle: shimmer),
                lineWidth: max(2.0, radius * 0.20)
            )
            // Upcoming-color pip at top-right rim (with miniature non-color symbol when symbols are enabled)
            let pipR = max(symbolMode == .highContrast ? 3.8 : 2.8, radius * (symbolMode == .highContrast ? 0.34 : 0.27))
            let pipCenter = CGPoint(x: center.x + radius * 0.56, y: center.y - radius * 0.56)
            let pipRect = CGRect(x: pipCenter.x - pipR, y: pipCenter.y - pipR, width: pipR * 2, height: pipR * 2)
            context.fill(Path(ellipseIn: pipRect), with: .color(sphereColors(for: alternate).core))
            context.stroke(Path(ellipseIn: pipRect), with: .color(.white.opacity(0.92)), lineWidth: 1.0)
            if symbolMode != .off {
                drawColorSymbol(
                    in: &context,
                    color: alternate,
                    center: pipCenter,
                    radius: pipR * 1.15,
                    highContrast: true
                )
            }

        case .fireball:
            let pulse = 0.85 + 0.15 * sin(time * 16.0)
            let haloR = radius * CGFloat(1.22 * pulse)
            let haloRect = CGRect(x: center.x - haloR, y: center.y - haloR, width: haloR * 2, height: haloR * 2)
            context.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(colors: [Color.orange.opacity(0.65), Color.red.opacity(0.25), .clear]),
                    center: center,
                    startRadius: radius * 0.4,
                    endRadius: haloR
                )
            )
            let grad = Gradient(stops: [
                .init(color: Color(red: 1.00, green: 0.98, blue: 0.82), location: 0.0),
                .init(color: Color(red: 1.00, green: 0.68, blue: 0.12), location: 0.48),
                .init(color: Color(red: 0.86, green: 0.18, blue: 0.04), location: 1.0),
            ])
            context.fill(circle, with: .radialGradient(grad, center: center, startRadius: radius * 0.05, endRadius: radius * 1.05))
            context.stroke(circle, with: .color(.white.opacity(0.85)), lineWidth: max(1.4, radius * 0.10))

        case .stone:
            let gradient = Gradient(stops: [
                .init(color: Color(red: 0.72, green: 0.76, blue: 0.81), location: 0.0),
                .init(color: Color(red: 0.44, green: 0.48, blue: 0.54), location: 0.55),
                .init(color: Color(red: 0.22, green: 0.25, blue: 0.30), location: 1.0),
            ])
            context.fill(
                circle,
                with: .radialGradient(
                    gradient,
                    center: CGPoint(x: center.x - radius * 0.28, y: center.y - radius * 0.28),
                    startRadius: radius * 0.1,
                    endRadius: radius * 1.1
                )
            )
            context.stroke(circle, with: .color(Color.black.opacity(0.45)), lineWidth: max(1.2, radius * 0.10))
            let inner = Path(ellipseIn: rect.insetBy(dx: radius * 0.24, dy: radius * 0.24))
            context.stroke(inner, with: .color(.white.opacity(0.32)), lineWidth: max(1, radius * 0.07))
            let rivetOffset = radius * 0.44
            let rivetR = max(1.3, radius * 0.09)
            for (sx, sy) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
                let p = CGPoint(x: center.x + sx * rivetOffset, y: center.y + sy * rivetOffset)
                let rRect = CGRect(x: p.x - rivetR, y: p.y - rivetR, width: rivetR * 2, height: rivetR * 2)
                context.fill(Path(ellipseIn: rRect), with: .color(.white.opacity(0.55)))
            }

        case .rainbow:
            let phase = Angle(radians: time * 1.4)
            let gradient = Gradient(colors: [
                Color(red: 1.0, green: 0.28, blue: 0.36),
                Color(red: 1.0, green: 0.76, blue: 0.18),
                Color(red: 0.22, green: 0.88, blue: 0.52),
                Color(red: 0.22, green: 0.62, blue: 1.00),
                Color(red: 0.72, green: 0.36, blue: 1.00),
                Color(red: 1.0, green: 0.28, blue: 0.36),
            ])
            context.fill(circle, with: .conicGradient(gradient, center: center, angle: phase))
            context.fill(
                circle,
                with: .radialGradient(
                    Gradient(colors: [.white.opacity(0.55), .clear, .black.opacity(0.24)]),
                    center: CGPoint(x: center.x - radius * 0.25, y: center.y - radius * 0.28),
                    startRadius: radius * 0.05,
                    endRadius: radius * 1.05
                )
            )
            context.stroke(circle, with: .color(.white.opacity(0.85)), lineWidth: max(1.4, radius * 0.10))
            drawStar(in: &context, center: center, outerRadius: radius * 0.46, innerRadius: radius * 0.20, points: 4, fill: .white.opacity(0.92))

        case .bomb:
            let gradient = Gradient(stops: [
                .init(color: Color(red: 0.34, green: 0.34, blue: 0.40), location: 0.0),
                .init(color: Color(red: 0.13, green: 0.13, blue: 0.17), location: 0.62),
                .init(color: Color(red: 0.04, green: 0.04, blue: 0.06), location: 1.0),
            ])
            context.fill(
                circle,
                with: .radialGradient(
                    gradient,
                    center: CGPoint(x: center.x - radius * 0.26, y: center.y - radius * 0.26),
                    startRadius: radius * 0.08,
                    endRadius: radius * 1.05
                )
            )
            let pulse = 0.70 + 0.30 * sin(time * 8.0)
            context.stroke(
                circle,
                with: .color(Color(red: 1.0, green: 0.46, blue: 0.12).opacity(pulse)),
                lineWidth: max(1.5, radius * 0.11)
            )
            drawStar(
                in: &context,
                center: center,
                outerRadius: radius * 0.48,
                innerRadius: radius * 0.22,
                points: 8,
                fill: Color(red: 1.0, green: 0.72, blue: 0.20).opacity(0.92)
            )
            let emberR = radius * 0.20
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - emberR, y: center.y - emberR, width: emberR * 2, height: emberR * 2)),
                with: .color(.white.opacity(0.90))
            )

        case let .wood(hits):
            let woodGrad = Gradient(stops: [
                .init(color: Color(red: 0.78, green: 0.58, blue: 0.36), location: 0.0),
                .init(color: Color(red: 0.56, green: 0.36, blue: 0.19), location: 0.58),
                .init(color: Color(red: 0.33, green: 0.19, blue: 0.09), location: 1.0),
            ])
            context.fill(
                circle,
                with: .radialGradient(
                    woodGrad,
                    center: CGPoint(x: center.x - radius * 0.25, y: center.y - radius * 0.25),
                    startRadius: radius * 0.08,
                    endRadius: radius * 1.1
                )
            )
            context.stroke(circle, with: .color(Color(red: 0.26, green: 0.14, blue: 0.06)), lineWidth: max(1.4, radius * 0.11))
            // Wood grain rings
            for ringScale in [0.68, 0.42] as [CGFloat] {
                let r = radius * ringScale
                context.stroke(
                    Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                    with: .color(Color(red: 0.30, green: 0.17, blue: 0.08).opacity(0.45)),
                    lineWidth: max(1.0, radius * 0.06)
                )
            }
            if hits <= 1 {
                var crack = Path()
                crack.move(to: CGPoint(x: center.x - radius * 0.58, y: center.y - radius * 0.42))
                crack.addLine(to: CGPoint(x: center.x - radius * 0.05, y: center.y - radius * 0.02))
                crack.addLine(to: CGPoint(x: center.x + radius * 0.52, y: center.y + radius * 0.46))
                crack.move(to: CGPoint(x: center.x - radius * 0.05, y: center.y - radius * 0.02))
                crack.addLine(to: CGPoint(x: center.x + radius * 0.38, y: center.y - radius * 0.48))
                context.stroke(crack, with: .color(.black.opacity(0.85)), lineWidth: max(1.5, radius * 0.12))
            }

        case .cloud:
            let cloudGrad = Gradient(stops: [
                .init(color: Color.white.opacity(0.96), location: 0.0),
                .init(color: Color(red: 0.85, green: 0.92, blue: 0.98).opacity(0.92), location: 0.65),
                .init(color: Color(red: 0.64, green: 0.77, blue: 0.90).opacity(0.88), location: 1.0),
            ])
            context.fill(circle, with: .radialGradient(cloudGrad, center: CGPoint(x: center.x, y: center.y - radius * 0.2), startRadius: radius * 0.1, endRadius: radius * 1.1))
            for (ox, oy, rr) in [(-0.42, 0.08, 0.42), (0.0, -0.22, 0.52), (0.42, 0.10, 0.40), (0.0, 0.24, 0.44)] as [(CGFloat, CGFloat, CGFloat)] {
                let pr = radius * rr
                let pCenter = CGPoint(x: center.x + radius * ox, y: center.y + radius * oy)
                context.fill(Path(ellipseIn: CGRect(x: pCenter.x - pr, y: pCenter.y - pr, width: pr * 2, height: pr * 2)), with: .color(.white.opacity(0.90)))
            }
            context.stroke(circle, with: .color(Color(red: 0.45, green: 0.62, blue: 0.80).opacity(0.65)), lineWidth: max(1.2, radius * 0.08))

        case let .blackHole(active, switches):
            let swirl = Angle(radians: active ? time * 3.2 : time * 0.4)
            let holeGrad = Gradient(colors: active ? [
                Color(red: 0.58, green: 0.26, blue: 0.94),
                Color(red: 0.16, green: 0.07, blue: 0.30),
                Color.black,
                Color(red: 0.46, green: 0.16, blue: 0.78),
            ] : [
                Color(red: 0.42, green: 0.42, blue: 0.50),
                Color(red: 0.22, green: 0.22, blue: 0.28),
                Color(red: 0.32, green: 0.32, blue: 0.40),
            ])
            context.fill(circle, with: .conicGradient(holeGrad, center: center, angle: swirl))
            let coreR = radius * (active ? 0.52 : 0.36)
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)),
                with: .color(active ? Color.black : Color(red: 0.16, green: 0.16, blue: 0.22))
            )
            context.stroke(
                circle,
                with: .color(active ? Color(red: 0.80, green: 0.46, blue: 1.0).opacity(0.92) : Color.white.opacity(0.45)),
                style: StrokeStyle(lineWidth: max(1.5, radius * 0.12), dash: switches ? [4, 3] : [])
            )

        case let .ghost(color, solid):
            context.drawLayer { ghostLayer in
                ghostLayer.opacity = solid ? 1.0 : 0.36
                drawColoredSphere(
                    in: &ghostLayer,
                    color: color,
                    center: center,
                    radius: radius,
                    circle: circle,
                    symbolMode: symbolMode,
                    increaseContrast: increaseContrast,
                    dark: dark
                )
            }
            if !solid {
                context.stroke(
                    circle,
                    with: .color(Color.white.opacity(0.75)),
                    style: StrokeStyle(lineWidth: max(1.2, radius * 0.10), dash: [3, 3])
                )
            }

        case let .duo(outer, inner):
            drawColoredSphere(
                in: &context,
                color: outer,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: symbolMode,
                increaseContrast: increaseContrast,
                dark: dark
            )
            let innerR = radius * 0.46
            let innerRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
            drawColoredSphere(
                in: &context,
                color: inner,
                center: center,
                radius: innerR,
                circle: Path(ellipseIn: innerRect),
                symbolMode: .off,
                increaseContrast: increaseContrast,
                dark: dark
            )
            context.stroke(Path(ellipseIn: innerRect), with: .color(.white.opacity(0.92)), lineWidth: max(1.4, radius * 0.10))

        case let .paint(color):
            drawColoredSphere(
                in: &context,
                color: color,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: symbolMode,
                increaseContrast: increaseContrast,
                dark: dark
            )
            // Pollen splash droplets rimming the paint bubble
            for i in 0..<4 {
                let a = Double(i) * (.pi * 0.5) + .pi * 0.25
                let p = CGPoint(x: center.x + CGFloat(cos(a)) * radius * 0.72, y: center.y + CGFloat(sin(a)) * radius * 0.72)
                let dr = max(2.0, radius * 0.18)
                context.fill(Path(ellipseIn: CGRect(x: p.x - dr, y: p.y - dr, width: dr * 2, height: dr * 2)), with: .color(.white.opacity(0.90)))
            }

        case let .plusMoves(color, delta):
            drawColoredSphere(
                in: &context,
                color: color,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: .off,
                increaseContrast: increaseContrast,
                dark: dark
            )
            context.stroke(circle, with: .color(Color(red: 0.72, green: 1.0, blue: 0.65).opacity(0.95)), lineWidth: max(1.6, radius * 0.14))
            let txt = Text("+\(delta)")
                .font(.system(size: max(9, radius * 0.86), weight: .black, design: .rounded))
                .foregroundColor(.white)
            context.draw(txt, at: center, anchor: .center)

        case let .minusMoves(color, delta):
            drawColoredSphere(
                in: &context,
                color: color,
                center: center,
                radius: radius,
                circle: circle,
                symbolMode: .off,
                increaseContrast: increaseContrast,
                dark: dark
            )
            context.stroke(circle, with: .color(Color(red: 1.0, green: 0.36, blue: 0.36).opacity(0.95)), lineWidth: max(1.6, radius * 0.14))
            let txt = Text("-\(delta)")
                .font(.system(size: max(9, radius * 0.86), weight: .black, design: .rounded))
                .foregroundColor(.white)
            context.draw(txt, at: center, anchor: .center)
        }
    }

    private static func drawColoredSphere(
        in context: inout GraphicsContext,
        color: BubbleColor,
        center: CGPoint,
        radius: CGFloat,
        circle: Path,
        symbolMode: ColorblindSymbolMode,
        increaseContrast: Bool = false,
        dark: Bool = false
    ) {
        let c = sphereColors(for: color)
        let gradient = Gradient(stops: [
            .init(color: c.light, location: 0.0),
            .init(color: c.core, location: 0.56),
            .init(color: c.deep, location: 1.0),
        ])
        let lightCenter = CGPoint(x: center.x - radius * 0.30, y: center.y - radius * 0.32)
        context.fill(
            circle,
            with: .radialGradient(gradient, center: lightCenter, startRadius: radius * 0.08, endRadius: radius * 1.15)
        )
        // Sea-glass inner rim glow + warm bottom caustic
        let causticRect = CGRect(
            x: center.x - radius * 0.52,
            y: center.y + radius * 0.26,
            width: radius * 1.04,
            height: radius * 0.48
        )
        context.fill(Path(ellipseIn: causticRect), with: .color(c.light.opacity(0.36)))

        // Delicate arched specular glint (hand-blown glass feel)
        let glintRect = CGRect(
            x: center.x - radius * 0.50,
            y: center.y - radius * 0.60,
            width: radius * 0.54,
            height: radius * 0.30
        )
        context.fill(Path(ellipseIn: glintRect), with: .color(.white.opacity(0.60)))
        let dotR = max(1.0, radius * 0.09)
        context.fill(
            Path(ellipseIn: CGRect(x: center.x + radius * 0.22 - dotR, y: center.y - radius * 0.48 - dotR, width: dotR * 2, height: dotR * 2)),
            with: .color(.white.opacity(0.45))
        )
        let outlineColor: Color = increaseContrast
            ? (dark ? Color.white.opacity(0.88) : Color.black.opacity(0.70))
            : (dark ? Color.white.opacity(0.30) : c.deep.opacity(0.32))
        context.stroke(
            circle,
            with: .color(outlineColor),
            lineWidth: max(increaseContrast ? 1.8 : 1.0, radius * (increaseContrast ? 0.12 : 0.07))
        )

        if symbolMode != .off {
            drawColorSymbol(
                in: &context,
                color: color,
                center: center,
                radius: radius,
                highContrast: symbolMode == .highContrast || increaseContrast
            )
        }
    }

    /// Naturalist botanical emblems (Blossom, Dewdrop, Bamboo Leaf, Sunburst, Honeycomb, Pawprint)
    /// providing distinct non-color silhouettes that harmonize with the Wingspan theme.
    private static func drawColorSymbol(
        in context: inout GraphicsContext,
        color: BubbleColor,
        center: CGPoint,
        radius: CGFloat,
        highContrast: Bool
    ) {
        let opacity: Double = highContrast ? 0.94 : 0.46
        let strokeW: CGFloat = max(1.2, radius * (highContrast ? 0.13 : 0.095))
        let r = radius * 0.40
        let inkColor = (color == .yellow && highContrast)
            ? Color.black.opacity(0.78)
            : Color.white.opacity(opacity)

        switch color {
        case .red: // 5-petal wildflower blossom
            for i in 0..<5 {
                let a = Double(i) * (2.0 * .pi / 5.0) - .pi / 2.0
                let px = center.x + CGFloat(cos(a)) * r * 0.56
                let py = center.y + CGFloat(sin(a)) * r * 0.56
                let pr = r * 0.36
                context.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(inkColor.opacity(highContrast ? 0.92 : 0.85)))
            }
            let cr = r * 0.24
            context.fill(Path(ellipseIn: CGRect(x: center.x - cr, y: center.y - cr, width: cr * 2, height: cr * 2)), with: .color(sphereColors(for: .red).deep.opacity(0.85)))

        case .blue: // Crisp water dewdrop
            var drop = Path()
            drop.move(to: CGPoint(x: center.x, y: center.y - r * 1.05))
            drop.addCurve(
                to: CGPoint(x: center.x, y: center.y + r * 0.95),
                control1: CGPoint(x: center.x + r * 0.92, y: center.y + r * 0.10),
                control2: CGPoint(x: center.x + r * 0.72, y: center.y + r * 0.95)
            )
            drop.addCurve(
                to: CGPoint(x: center.x, y: center.y - r * 1.05),
                control1: CGPoint(x: center.x - r * 0.72, y: center.y + r * 0.95),
                control2: CGPoint(x: center.x - r * 0.92, y: center.y + r * 0.10)
            )
            context.stroke(drop, with: .color(inkColor), style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round))

        case .green: // Bamboo leaf with midrib
            var leaf = Path()
            let tip = CGPoint(x: center.x + r * 0.72, y: center.y - r * 0.78)
            let base = CGPoint(x: center.x - r * 0.72, y: center.y + r * 0.78)
            leaf.move(to: base)
            leaf.addQuadCurve(to: tip, control: CGPoint(x: center.x - r * 0.56, y: center.y - r * 0.56))
            leaf.addQuadCurve(to: base, control: CGPoint(x: center.x + r * 0.56, y: center.y + r * 0.56))
            context.stroke(leaf, with: .color(inkColor), style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round))
            var vein = Path()
            vein.move(to: CGPoint(x: base.x + r * 0.25, y: base.y - r * 0.25))
            vein.addLine(to: CGPoint(x: tip.x - r * 0.25, y: tip.y + r * 0.25))
            context.stroke(vein, with: .color(inkColor.opacity(0.8)), lineWidth: max(0.9, strokeW * 0.65))

        case .yellow: // 4-point sunburst
            drawStar(in: &context, center: center, outerRadius: r * 1.08, innerRadius: r * 0.44, points: 4, fill: inkColor)

        case .purple: // Botanical honeycomb hexagon
            var path = Path()
            for i in 0..<6 {
                let angle = Double(i) * (.pi / 3.0) - .pi / 6.0
                let pt = CGPoint(x: center.x + CGFloat(cos(angle)) * r * 0.95, y: center.y + CGFloat(sin(angle)) * r * 0.95)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            context.stroke(path, with: .color(inkColor), style: StrokeStyle(lineWidth: strokeW, lineJoin: .round))
            let dotR = r * 0.22
            context.fill(Path(ellipseIn: CGRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2)), with: .color(inkColor))

        case .orange: // Cozy sanctuary pawprint (central pad + 3 toes)
            let padW = r * 0.92
            let padH = r * 0.68
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - padW * 0.5, y: center.y - padH * 0.12, width: padW, height: padH)),
                with: .color(inkColor)
            )
            let toeR = r * 0.26
            let toes: [(CGFloat, CGFloat)] = [(-0.56, -0.34), (0.0, -0.62), (0.56, -0.34)]
            for (tx, ty) in toes {
                let p = CGPoint(x: center.x + tx * r, y: center.y + ty * r)
                context.fill(Path(ellipseIn: CGRect(x: p.x - toeR, y: p.y - toeR, width: toeR * 2, height: toeR * 2)), with: .color(inkColor))
            }
        }
    }

    private static func drawStar(
        in context: inout GraphicsContext,
        center: CGPoint,
        outerRadius: CGFloat,
        innerRadius: CGFloat,
        points: Int,
        fill: Color
    ) {
        var path = Path()
        let total = points * 2
        for i in 0..<total {
            let r = (i % 2 == 0) ? outerRadius : innerRadius
            let angle = Double(i) * .pi / Double(points) - .pi / 2.0
            let pt = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        context.fill(path, with: .color(fill))
    }
}
