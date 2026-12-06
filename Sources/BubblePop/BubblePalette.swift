import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

/// Tactile Modern Glassy Arcade color system and vector glyph renderer for Light & Dark modes.
enum BubblePalette {
    struct SphereColors {
        let light: Color
        let core: Color
        let deep: Color
        let glow: Color
    }

    static func sphereColors(for color: BubbleColor) -> SphereColors {
        switch color {
        case .red:
            return SphereColors(
                light: Color(red: 1.00, green: 0.48, blue: 0.52),
                core: Color(red: 0.90, green: 0.16, blue: 0.27),
                deep: Color(red: 0.52, green: 0.05, blue: 0.14),
                glow: Color(red: 1.00, green: 0.32, blue: 0.40)
            )
        case .blue:
            return SphereColors(
                light: Color(red: 0.45, green: 0.78, blue: 1.00),
                core: Color(red: 0.12, green: 0.48, blue: 0.95),
                deep: Color(red: 0.05, green: 0.20, blue: 0.56),
                glow: Color(red: 0.25, green: 0.65, blue: 1.00)
            )
        case .green:
            return SphereColors(
                light: Color(red: 0.48, green: 0.95, blue: 0.68),
                core: Color(red: 0.10, green: 0.72, blue: 0.40),
                deep: Color(red: 0.04, green: 0.36, blue: 0.19),
                glow: Color(red: 0.22, green: 0.88, blue: 0.52)
            )
        case .yellow:
            return SphereColors(
                light: Color(red: 1.00, green: 0.93, blue: 0.48),
                core: Color(red: 0.96, green: 0.72, blue: 0.08),
                deep: Color(red: 0.60, green: 0.38, blue: 0.02),
                glow: Color(red: 1.00, green: 0.82, blue: 0.20)
            )
        case .purple:
            return SphereColors(
                light: Color(red: 0.82, green: 0.60, blue: 1.00),
                core: Color(red: 0.56, green: 0.24, blue: 0.90),
                deep: Color(red: 0.29, green: 0.09, blue: 0.54),
                glow: Color(red: 0.70, green: 0.40, blue: 1.00)
            )
        case .orange:
            return SphereColors(
                light: Color(red: 1.00, green: 0.72, blue: 0.42),
                core: Color(red: 0.96, green: 0.43, blue: 0.12),
                deep: Color(red: 0.58, green: 0.20, blue: 0.03),
                glow: Color(red: 1.00, green: 0.56, blue: 0.22)
            )
        }
    }

    static func accentColor(for kind: BubbleKind) -> Color {
        switch kind {
        case let .color(c): return sphereColors(for: c).core
        case .stone: return Color(red: 0.48, green: 0.53, blue: 0.60)
        case .rainbow: return Color(red: 0.85, green: 0.42, blue: 0.98)
        case .bomb: return Color(red: 0.98, green: 0.42, blue: 0.18)
        }
    }

    static func worldBackdropColors(for world: WorldTheme, dark: Bool) -> [Color] {
        switch (world, dark) {
        case (.coastalGlass, false):
            return [Color(red: 0.91, green: 0.97, blue: 1.00), Color(red: 0.84, green: 0.93, blue: 0.98)]
        case (.coastalGlass, true):
            return [Color(red: 0.06, green: 0.13, blue: 0.20), Color(red: 0.04, green: 0.08, blue: 0.14)]
        case (.prismCavern, false):
            return [Color(red: 0.99, green: 0.94, blue: 0.90), Color(red: 0.94, green: 0.88, blue: 0.96)]
        case (.prismCavern, true):
            return [Color(red: 0.16, green: 0.10, blue: 0.18), Color(red: 0.09, green: 0.06, blue: 0.12)]
        case (.deepCosmos, false):
            return [Color(red: 0.90, green: 0.92, blue: 0.99), Color(red: 0.84, green: 0.86, blue: 0.97)]
        case (.deepCosmos, true):
            return [Color(red: 0.05, green: 0.07, blue: 0.16), Color(red: 0.03, green: 0.03, blue: 0.09)]
        }
    }

    static func worldAccent(for world: WorldTheme) -> Color {
        switch world {
        case .coastalGlass: return Color(red: 0.10, green: 0.56, blue: 0.88)
        case .prismCavern: return Color(red: 0.84, green: 0.36, blue: 0.52)
        case .deepCosmos: return Color(red: 0.44, green: 0.38, blue: 0.94)
        }
    }

    static func drawBubble(
        in context: inout GraphicsContext,
        kind: BubbleKind,
        center: CGPoint,
        radius: CGFloat,
        symbolMode: ColorblindSymbolMode,
        time: Double
    ) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let circle = Path(ellipseIn: rect)

        // Subtle contact drop shadow
        let shadowRect = rect.offsetBy(dx: 0, dy: radius * 0.10)
        context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.22)))

        switch kind {
        case let .color(color):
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
            // Bottom inner caustic reflection
            let causticRect = CGRect(
                x: center.x - radius * 0.50,
                y: center.y + radius * 0.30,
                width: radius * 1.0,
                height: radius * 0.44
            )
            context.fill(Path(ellipseIn: causticRect), with: .color(c.light.opacity(0.32)))

            // Crisp specular glass glint
            let glintRect = CGRect(
                x: center.x - radius * 0.52,
                y: center.y - radius * 0.62,
                width: radius * 0.56,
                height: radius * 0.34
            )
            context.fill(Path(ellipseIn: glintRect), with: .color(.white.opacity(0.58)))
            context.stroke(circle, with: .color(.white.opacity(0.26)), lineWidth: max(1, radius * 0.07))

            if symbolMode != .off {
                drawColorSymbol(
                    in: &context,
                    color: color,
                    center: center,
                    radius: radius,
                    highContrast: symbolMode == .highContrast
                )
            }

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
            // Metallic inner bevel + 4 corner rivets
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
            // Soft glass dome overlay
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
            // Glowing ember core / burst icon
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
        }
    }

    private static func drawColorSymbol(
        in context: inout GraphicsContext,
        color: BubbleColor,
        center: CGPoint,
        radius: CGFloat,
        highContrast: Bool
    ) {
        let opacity: Double = highContrast ? 0.92 : 0.42
        let strokeW: CGFloat = max(1.3, radius * (highContrast ? 0.14 : 0.10))
        let r = radius * 0.38
        let strokeColor = (color == .yellow && highContrast)
            ? Color.black.opacity(0.75)
            : Color.white.opacity(opacity)

        switch color {
        case .red:
            // Inner ring
            let ring = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            context.stroke(ring, with: .color(strokeColor), lineWidth: strokeW)
        case .blue:
            // Diamond
            var path = Path()
            path.move(to: CGPoint(x: center.x, y: center.y - r))
            path.addLine(to: CGPoint(x: center.x + r, y: center.y))
            path.addLine(to: CGPoint(x: center.x, y: center.y + r))
            path.addLine(to: CGPoint(x: center.x - r, y: center.y))
            path.closeSubpath()
            context.stroke(path, with: .color(strokeColor), lineWidth: strokeW)
        case .green:
            // Triangle
            var path = Path()
            path.move(to: CGPoint(x: center.x, y: center.y - r))
            path.addLine(to: CGPoint(x: center.x + r * 0.95, y: center.y + r * 0.75))
            path.addLine(to: CGPoint(x: center.x - r * 0.95, y: center.y + r * 0.75))
            path.closeSubpath()
            context.stroke(path, with: .color(strokeColor), lineWidth: strokeW)
        case .yellow:
            // 4-point star
            drawStar(in: &context, center: center, outerRadius: r * 1.05, innerRadius: r * 0.45, points: 4, fill: strokeColor)
        case .purple:
            // Hexagon
            var path = Path()
            for i in 0..<6 {
                let angle = Double(i) * (.pi / 3.0) - .pi / 6.0
                let pt = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            context.stroke(path, with: .color(strokeColor), lineWidth: strokeW)
        case .orange:
            // Plus / Cross
            var path = Path()
            path.move(to: CGPoint(x: center.x - r * 0.85, y: center.y))
            path.addLine(to: CGPoint(x: center.x + r * 0.85, y: center.y))
            path.move(to: CGPoint(x: center.x, y: center.y - r * 0.85))
            path.addLine(to: CGPoint(x: center.x, y: center.y + r * 0.85))
            context.stroke(path, with: .color(strokeColor), style: StrokeStyle(lineWidth: strokeW * 1.15, lineCap: .round))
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
