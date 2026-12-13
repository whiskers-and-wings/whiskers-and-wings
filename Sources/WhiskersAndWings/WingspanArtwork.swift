import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-inspired naturalist field-guide illustrations and live animated companions:
/// Rusty the Red Panda, Mochi the Cat, and Pip the Songbird, plus botanical habitat backdrops.
enum WingspanArtwork {
    // MARK: - Botanical Habitat Backdrops (Wingspan Parchment & Watercolor Style)

    static func drawHabitatBackdrop(
        in context: inout GraphicsContext,
        rect: CGRect,
        world: WorldTheme,
        dark: Bool,
        time: Double,
        reduceMotion: Bool
    ) {
        let t = reduceMotion ? 0.0 : time

        switch world {
        case .redPandaGrove:
            // Misty Himalayan bamboo stalks framing left & right edges + delicate rhododendron petals
            let stalkBase = dark ? Color(red: 0.34, green: 0.62, blue: 0.44) : Color(red: 0.32, green: 0.56, blue: 0.38)
            let stalkSpecs: [(xFrac: Double, width: CGFloat, phase: Double, opacity: Double)] = [
                (0.05, 8, 0.0, 0.16),
                (0.11, 5, 1.2, 0.11),
                (0.89, 5, 2.3, 0.11),
                (0.95, 8, 0.7, 0.16),
            ]
            for spec in stalkSpecs {
                let sway = CGFloat(sin(t * 0.45 + spec.phase)) * 6.0
                let baseX = rect.minX + rect.width * spec.xFrac
                var stalk = Path()
                stalk.move(to: CGPoint(x: baseX, y: rect.maxY))
                stalk.addQuadCurve(
                    to: CGPoint(x: baseX + sway, y: rect.minY),
                    control: CGPoint(x: baseX + sway * 0.4, y: rect.midY)
                )
                context.stroke(stalk, with: .color(stalkBase.opacity(spec.opacity)), lineWidth: spec.width)

                // Bamboo segment nodes + paired watercolor leaves
                for seg in 1...6 {
                    let frac = Double(seg) / 7.0
                    let ny = rect.maxY - rect.height * frac
                    let nx = baseX + sway * CGFloat(frac)
                    var node = Path()
                    node.move(to: CGPoint(x: nx - spec.width * 0.7, y: ny))
                    node.addLine(to: CGPoint(x: nx + spec.width * 0.7, y: ny))
                    context.stroke(node, with: .color(stalkBase.opacity(spec.opacity * 1.35)), lineWidth: 1.5)

                    let dir: CGFloat = spec.xFrac < 0.5 ? 1 : -1
                    drawLeaf(
                        in: &context,
                        origin: CGPoint(x: nx, y: ny),
                        angle: dir > 0 ? -0.45 : (.pi + 0.45),
                        length: 22,
                        width: 7,
                        color: stalkBase.opacity(spec.opacity * 1.15)
                    )
                }
            }
            // Soft drifting mountain mist & rhododendron petals
            for i in 0..<7 {
                let seed = Double(i) * 1.91
                let x = rect.minX + rect.width * (0.12 + 0.76 * (0.5 + 0.5 * sin(seed * 2.1 + t * 0.14)))
                let yFrac = (t * 0.018 + seed * 0.37).truncatingRemainder(dividingBy: 1.0)
                let y = rect.minY + rect.height * yFrac
                let petalColor = (i % 2 == 0)
                    ? Color(red: 0.94, green: 0.52, blue: 0.58).opacity(dark ? 0.14 : 0.18)
                    : Color(red: 0.42, green: 0.70, blue: 0.48).opacity(dark ? 0.12 : 0.14)
                drawLeaf(in: &context, origin: CGPoint(x: x, y: y), angle: seed + t * 0.4, length: 10, width: 4.5, color: petalColor)
            }

        case .sunlitCatLoft:
            // Warm slanting sunlit conservatory window beams + trailing botanical ivy along top corners
            let beamColor = dark
                ? Color(red: 1.00, green: 0.80, blue: 0.48).opacity(0.05)
                : Color(red: 1.00, green: 0.84, blue: 0.52).opacity(0.14)
            for i in 0..<3 {
                let drift = CGFloat(sin(t * 0.16 + Double(i) * 1.7)) * 14
                let x0 = rect.minX + rect.width * (0.20 + Double(i) * 0.30) + drift
                var shaft = Path()
                shaft.move(to: CGPoint(x: x0 - 26, y: rect.minY))
                shaft.addLine(to: CGPoint(x: x0 + 26, y: rect.minY))
                shaft.addLine(to: CGPoint(x: x0 - 75, y: rect.maxY))
                shaft.addLine(to: CGPoint(x: x0 - 135, y: rect.maxY))
                shaft.closeSubpath()
                context.fill(shaft, with: .color(beamColor))
            }
            // Delicate potted trailing ivy on left & right window frame
            let ivyColor = dark ? Color(red: 0.40, green: 0.68, blue: 0.46) : Color(red: 0.34, green: 0.56, blue: 0.36)
            for side in [-1.0, 1.0] {
                let startX = side < 0 ? rect.minX + 12 : rect.maxX - 12
                var vine = Path()
                vine.move(to: CGPoint(x: startX, y: rect.minY))
                for step in 1...7 {
                    let frac = Double(step) / 10.0
                    let vx = startX - CGFloat(side) * CGFloat(sin(Double(step) * 0.9 + t * 0.3) * 8 + 6)
                    let vy = rect.minY + rect.height * frac
                    vine.addLine(to: CGPoint(x: vx, y: vy))
                    drawLeaf(
                        in: &context,
                        origin: CGPoint(x: vx, y: vy),
                        angle: side < 0 ? 0.55 : (.pi - 0.55),
                        length: 15,
                        width: 8,
                        color: ivyColor.opacity(dark ? 0.16 : 0.18)
                    )
                }
                context.stroke(vine, with: .color(ivyColor.opacity(0.14)), lineWidth: 1.5)
            }
            // Floating sunlit dust motes
            for i in 0..<12 {
                let seed = Double(i) * 2.13
                let x = rect.minX + rect.width * (0.10 + 0.80 * (0.5 + 0.5 * sin(seed * 1.9 + t * 0.08)))
                let y = rect.minY + rect.height * (0.12 + 0.76 * (0.5 + 0.5 * cos(seed * 1.4 + t * 0.06)))
                let r = CGFloat(1.8 + Double(i % 3) * 0.8)
                let alpha = 0.10 + 0.12 * (0.5 + 0.5 * sin(t * 1.3 + seed))
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(Color(red: 1.0, green: 0.84, blue: 0.52).opacity(alpha))
                )
            }

        case .songbirdCanopy:
            // Airy Wingspan botanical cherry-blossom branches & soft dawn clouds / twinkling stars
            let branchColor = dark ? Color(red: 0.52, green: 0.44, blue: 0.50) : Color(red: 0.46, green: 0.35, blue: 0.32)
            let blossomPink = Color(red: 0.98, green: 0.68, blue: 0.76)

            // Left & right corner cherry-blossom boughs
            for side in [-1.0, 1.0] {
                let anchorX = side < 0 ? rect.minX : rect.maxX
                let tipX = side < 0 ? rect.minX + rect.width * 0.26 : rect.maxX - rect.width * 0.26
                let baseY = rect.minY + rect.height * (side < 0 ? 0.54 : 0.66)
                let tipY = baseY - 26 + CGFloat(sin(t * 0.5 + side)) * 4
                var bough = Path()
                bough.move(to: CGPoint(x: anchorX, y: baseY))
                bough.addQuadCurve(to: CGPoint(x: tipX, y: tipY), control: CGPoint(x: (anchorX + tipX) * 0.5, y: baseY - 6))
                context.stroke(bough, with: .color(branchColor.opacity(dark ? 0.26 : 0.24)), lineWidth: 2.5)

                for b in 1...4 {
                    let f = Double(b) / 4.2
                    let bx = anchorX + (tipX - anchorX) * f
                    let by = baseY + (tipY - baseY) * f
                    drawBlossom(in: &context, center: CGPoint(x: bx, y: by), radius: 7.5, color: blossomPink.opacity(dark ? 0.24 : 0.34))
                }
            }
            // Delicate floating petals & subtle stars
            for i in 0..<14 {
                let h1 = sin(Double(i + 1) * 14.37) * 43758.5453
                let h2 = sin(Double(i + 1) * 51.91) * 24634.6345
                let x = rect.minX + rect.width * (h1 - floor(h1))
                let y = rect.minY + rect.height * (h2 - floor(h2))
                if dark {
                    let twinkle = 0.14 + 0.24 * (0.5 + 0.5 * sin(t * 1.4 + Double(i)))
                    let r = CGFloat(1.1 + Double(i % 3) * 0.6)
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(twinkle)))
                } else {
                    drawLeaf(in: &context, origin: CGPoint(x: x, y: y), angle: Double(i) + t * 0.3, length: 7, width: 4, color: blossomPink.opacity(0.24))
                }
            }
        }
    }

    // MARK: - Interactive Companion Renderer (Rusty / Mochi / Pip)

    static func drawCompanion(
        in context: inout GraphicsContext,
        world: WorldTheme,
        center: CGPoint,
        size: CGFloat,
        mood: CompanionMood,
        aimAngleRadians: Double,
        time: Double,
        reduceMotion: Bool
    ) {
        let t = reduceMotion ? 0.0 : time
        let lookX = CGFloat(cos(aimAngleRadians)) * size * 0.055
        let lookY = CGFloat(-sin(aimAngleRadians)) * size * 0.035

        // Gentle mood-driven bounce
        let bounceY: CGFloat
        switch mood {
        case .celebrate, .victory:
            bounceY = reduceMotion ? 0 : -abs(CGFloat(sin(t * 7.5))) * size * 0.12
        case .swap:
            bounceY = reduceMotion ? 0 : -CGFloat(sin(t * 10.0)) * size * 0.05
        case .danger:
            bounceY = reduceMotion ? 0 : CGFloat(sin(t * 24.0)) * size * 0.025
        case .idle, .aiming:
            bounceY = reduceMotion ? 0 : CGFloat(sin(t * 2.2)) * size * 0.025
        }

        let origin = CGPoint(x: center.x, y: center.y + bounceY)

        switch world {
        case .redPandaGrove:
            drawRustyRedPanda(in: &context, origin: origin, size: size, mood: mood, look: CGPoint(x: lookX, y: lookY), time: t)
        case .sunlitCatLoft:
            drawMochiCat(in: &context, origin: origin, size: size, mood: mood, look: CGPoint(x: lookX, y: lookY), time: t)
        case .songbirdCanopy:
            drawPipSongbird(in: &context, origin: origin, size: size, mood: mood, look: CGPoint(x: lookX, y: lookY), time: t)
        }
    }

    /// Rusty the Red Panda — ringed cinnamon tail, cream cheeks, white-tipped ears,
    /// stands up with paws raised in classic red-panda celebration on big combos!
    private static func drawRustyRedPanda(
        in context: inout GraphicsContext,
        origin: CGPoint,
        size: CGFloat,
        mood: CompanionMood,
        look: CGPoint,
        time: Double
    ) {
        let rust = Color(red: 0.80, green: 0.32, blue: 0.14)
        let rustLight = Color(red: 0.93, green: 0.49, blue: 0.24)
        let espresso = Color(red: 0.22, green: 0.12, blue: 0.09)
        let cream = Color(red: 0.98, green: 0.94, blue: 0.86)

        // Fluffy ringed tail curling out to the left
        let tailWag = CGFloat(sin(time * (mood == .celebrate ? 9.0 : 2.6))) * size * 0.05
        let tailRect = CGRect(
            x: origin.x - size * 0.52,
            y: origin.y + size * 0.06 + tailWag,
            width: size * 0.44,
            height: size * 0.22
        )
        let tailPath = Path(roundedRect: tailRect, cornerRadius: size * 0.11)
        context.fill(tailPath, with: .color(rust))
        // Ring stripes on tail
        for stripe in 0..<3 {
            let sx = tailRect.minX + size * (0.08 + Double(stripe) * 0.11)
            let sRect = CGRect(x: sx, y: tailRect.minY + 1, width: size * 0.045, height: tailRect.height - 2)
            context.fill(Path(roundedRect: sRect, cornerRadius: 2), with: .color(espresso.opacity(0.65)))
        }

        // Round cozy body
        let bodyRect = CGRect(x: origin.x - size * 0.28, y: origin.y - size * 0.02, width: size * 0.56, height: size * 0.44)
        context.fill(Path(ellipseIn: bodyRect), with: .color(espresso))
        let chestRect = CGRect(x: origin.x - size * 0.20, y: origin.y + size * 0.04, width: size * 0.40, height: size * 0.28)
        context.fill(Path(ellipseIn: chestRect), with: .color(rust))

        // Classic adorable "Red Panda Stand" paws raised high on celebrate / victory / danger!
        let pawsUp = (mood == .celebrate || mood == .victory || mood == .danger)
        let pawY = pawsUp ? origin.y - size * 0.16 : origin.y + size * 0.18
        for side in [-1.0, 1.0] {
            let px = origin.x + CGFloat(side) * size * (pawsUp ? 0.30 : 0.20)
            let pawRect = CGRect(x: px - size * 0.075, y: pawY - size * 0.065, width: size * 0.15, height: size * 0.13)
            context.fill(Path(ellipseIn: pawRect), with: .color(espresso))
        }

        // Head
        let headCenter = CGPoint(x: origin.x + look.x * 0.4, y: origin.y - size * 0.16 + look.y * 0.3)
        let headR = size * 0.26

        // White-tipped rounded ears
        for side in [-1.0, 1.0] {
            let earC = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.72, y: headCenter.y - headR * 0.74)
            let earR = headR * 0.38
            context.fill(Path(ellipseIn: CGRect(x: earC.x - earR, y: earC.y - earR, width: earR * 2, height: earR * 2)), with: .color(cream))
            let innerR = earR * 0.62
            context.fill(Path(ellipseIn: CGRect(x: earC.x - innerR, y: earC.y - innerR + 1, width: innerR * 2, height: innerR * 2)), with: .color(rust))
        }

        // Main head fill
        let headRect = CGRect(x: headCenter.x - headR * 1.08, y: headCenter.y - headR * 0.94, width: headR * 2.16, height: headR * 1.88)
        context.fill(
            Path(ellipseIn: headRect),
            with: .radialGradient(Gradient(colors: [rustLight, rust]), center: CGPoint(x: headCenter.x, y: headCenter.y - headR * 0.3), startRadius: 2, endRadius: headR * 1.2)
        )

        // Cream cheek tufts & eyebrows (signature red panda markings)
        for side in [-1.0, 1.0] {
            let cheek = CGRect(
                x: headCenter.x + CGFloat(side) * headR * 0.56 - headR * 0.34,
                y: headCenter.y + headR * 0.06,
                width: headR * 0.68,
                height: headR * 0.52
            )
            context.fill(Path(ellipseIn: cheek), with: .color(cream))
            let brow = CGRect(
                x: headCenter.x + CGFloat(side) * headR * 0.34 - headR * 0.16,
                y: headCenter.y - headR * 0.38,
                width: headR * 0.32,
                height: headR * 0.20
            )
            context.fill(Path(ellipseIn: brow), with: .color(cream))
        }

        // Cream muzzle + tiny espresso nose
        let muzzle = CGRect(x: headCenter.x - headR * 0.36, y: headCenter.y + headR * 0.06, width: headR * 0.72, height: headR * 0.52)
        context.fill(Path(ellipseIn: muzzle), with: .color(cream))
        let nose = CGRect(x: headCenter.x - headR * 0.14, y: headCenter.y + headR * 0.12, width: headR * 0.28, height: headR * 0.18)
        context.fill(Path(ellipseIn: nose), with: .color(espresso))

        // Expressive eyes tracking aim
        let blinking = sin(time * 0.95) > 0.96 && mood == .idle
        for side in [-1.0, 1.0] {
            let ex = headCenter.x + CGFloat(side) * headR * 0.38 + look.x * 0.35
            let ey = headCenter.y - headR * 0.06 + look.y * 0.35
            if blinking || mood == .victory {
                var arc = Path()
                arc.addArc(center: CGPoint(x: ex, y: ey + 1), radius: headR * 0.14, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
                context.stroke(arc, with: .color(espresso), lineWidth: 1.8)
            } else {
                let er = headR * 0.15
                context.fill(Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2)), with: .color(espresso))
                let shineR = er * 0.40
                context.fill(Path(ellipseIn: CGRect(x: ex - er * 0.35, y: ey - er * 0.45, width: shineR, height: shineR)), with: .color(.white))
            }
        }

        // Emote sparkles / tiny bamboo leaf
        if mood == .celebrate || mood == .victory {
            drawEmoteText(in: &context, text: "✨", at: CGPoint(x: origin.x + size * 0.34, y: origin.y - size * 0.42), color: .orange, size: size * 0.22)
        } else if mood == .danger {
            drawEmoteText(in: &context, text: "!", at: CGPoint(x: origin.x + size * 0.32, y: origin.y - size * 0.44), color: .red, size: size * 0.26)
        }
    }

    /// Mochi the Cat — warm ginger-and-cream watercolor tabby, affectionate slow blinks,
    /// laser-dot pupil tracking, question-mark tail, and purr hearts on combos!
    private static func drawMochiCat(
        in context: inout GraphicsContext,
        origin: CGPoint,
        size: CGFloat,
        mood: CompanionMood,
        look: CGPoint,
        time: Double
    ) {
        let ginger = Color(red: 0.90, green: 0.56, blue: 0.26)
        let gingerDeep = Color(red: 0.72, green: 0.38, blue: 0.16)
        let cream = Color(red: 0.99, green: 0.95, blue: 0.88)
        let emerald = Color(red: 0.22, green: 0.68, blue: 0.46)
        let ink = Color(red: 0.20, green: 0.14, blue: 0.12)

        // Question-mark tail swishing gently
        let swish = CGFloat(sin(time * (mood == .celebrate ? 7.0 : 2.2))) * size * 0.08
        var tail = Path()
        tail.move(to: CGPoint(x: origin.x - size * 0.18, y: origin.y + size * 0.26))
        tail.addCurve(
            to: CGPoint(x: origin.x - size * 0.40 + swish, y: origin.y - size * 0.16),
            control1: CGPoint(x: origin.x - size * 0.46, y: origin.y + size * 0.22),
            control2: CGPoint(x: origin.x - size * 0.52, y: origin.y - size * 0.04)
        )
        context.stroke(tail, with: .color(ginger), style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round))

        // Seated cat silhouette
        let bodyRect = CGRect(x: origin.x - size * 0.25, y: origin.y - size * 0.02, width: size * 0.50, height: size * 0.44)
        context.fill(Path(ellipseIn: bodyRect), with: .color(ginger))
        let bibRect = CGRect(x: origin.x - size * 0.14, y: origin.y + size * 0.06, width: size * 0.28, height: size * 0.30)
        context.fill(Path(ellipseIn: bibRect), with: .color(cream))

        // Curled cream paws (or playful swipe paw on swap!)
        for side in [-1.0, 1.0] {
            let lifted = (mood == .swap && side > 0) || mood == .celebrate
            let py = lifted ? origin.y + size * 0.04 : origin.y + size * 0.34
            let px = origin.x + CGFloat(side) * size * 0.14
            context.fill(
                Path(ellipseIn: CGRect(x: px - size * 0.075, y: py - size * 0.055, width: size * 0.15, height: size * 0.11)),
                with: .color(cream)
            )
        }

        // Head
        let headCenter = CGPoint(x: origin.x + look.x * 0.45, y: origin.y - size * 0.16 + look.y * 0.35)
        let headR = size * 0.25

        // Pointed feline ears
        for side in [-1.0, 1.0] {
            var ear = Path()
            let baseInner = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.22, y: headCenter.y - headR * 0.72)
            let tip = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.88, y: headCenter.y - headR * 1.24)
            let baseOuter = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.94, y: headCenter.y - headR * 0.28)
            ear.move(to: baseInner)
            ear.addLine(to: tip)
            ear.addLine(to: baseOuter)
            ear.closeSubpath()
            context.fill(ear, with: .color(ginger))
            // Soft pink inner ear
            var inner = Path()
            inner.move(to: CGPoint(x: (baseInner.x + tip.x) * 0.5, y: (baseInner.y + tip.y) * 0.5 + 2))
            inner.addLine(to: CGPoint(x: tip.x - CGFloat(side) * 3, y: tip.y + 4))
            inner.addLine(to: CGPoint(x: (baseOuter.x + tip.x) * 0.5 - CGFloat(side) * 2, y: (baseOuter.y + tip.y) * 0.5 + 1))
            inner.closeSubpath()
            context.fill(inner, with: .color(Color(red: 0.98, green: 0.74, blue: 0.76)))
        }

        let headRect = CGRect(x: headCenter.x - headR * 1.06, y: headCenter.y - headR * 0.90, width: headR * 2.12, height: headR * 1.80)
        context.fill(Path(ellipseIn: headRect), with: .radialGradient(Gradient(colors: [ginger, gingerDeep]), center: CGPoint(x: headCenter.x, y: headCenter.y - headR * 0.2), startRadius: 2, endRadius: headR * 1.2))
        // Cream lower cheeks
        let chin = CGRect(x: headCenter.x - headR * 0.58, y: headCenter.y + headR * 0.04, width: headR * 1.16, height: headR * 0.74)
        context.fill(Path(ellipseIn: chin), with: .color(cream))

        // Forehead tabby stripes
        for i in -1...1 {
            var stripe = Path()
            let sx = headCenter.x + CGFloat(i) * headR * 0.24
            stripe.move(to: CGPoint(x: sx, y: headCenter.y - headR * 0.82))
            stripe.addLine(to: CGPoint(x: sx, y: headCenter.y - headR * 0.50))
            context.stroke(stripe, with: .color(gingerDeep.opacity(0.65)), lineWidth: 1.6)
        }

        // Slow blink cat kiss when idle or victory; big bright emerald eyes tracking aim
        let slowBlink = (sin(time * 0.75) > 0.92 && mood == .idle) || mood == .victory
        for side in [-1.0, 1.0] {
            let ex = headCenter.x + CGFloat(side) * headR * 0.40 + look.x * 0.35
            let ey = headCenter.y - headR * 0.06 + look.y * 0.35
            if slowBlink {
                var arc = Path()
                arc.addArc(center: CGPoint(x: ex, y: ey + 1), radius: headR * 0.16, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
                context.stroke(arc, with: .color(ink), lineWidth: 1.8)
            } else {
                let er = headR * 0.20
                context.fill(Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2)), with: .color(emerald))
                let pupilR = er * (mood == .aiming || mood == .danger ? 0.72 : 0.54)
                context.fill(Path(ellipseIn: CGRect(x: ex - pupilR, y: ey - pupilR, width: pupilR * 2, height: pupilR * 2)), with: .color(ink))
                let glint = er * 0.35
                context.fill(Path(ellipseIn: CGRect(x: ex - er * 0.38, y: ey - er * 0.46, width: glint, height: glint)), with: .color(.white))
            }
        }

        // Pink triangle nose + delicate whiskers
        let nose = CGRect(x: headCenter.x - headR * 0.11, y: headCenter.y + headR * 0.14, width: headR * 0.22, height: headR * 0.14)
        context.fill(Path(ellipseIn: nose), with: .color(Color(red: 0.95, green: 0.56, blue: 0.62)))
        for side in [-1.0, 1.0] {
            for wy in [-0.04, 0.14] {
                var w = Path()
                w.move(to: CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.42, y: headCenter.y + headR * (0.22 + wy)))
                w.addLine(to: CGPoint(x: headCenter.x + CGFloat(side) * headR * 1.18, y: headCenter.y + headR * (0.16 + wy * 1.8)))
                context.stroke(w, with: .color(ink.opacity(0.45)), lineWidth: 1.0)
            }
        }

        if mood == .celebrate || mood == .victory {
            drawEmoteText(in: &context, text: "♥", at: CGPoint(x: origin.x + size * 0.34, y: origin.y - size * 0.44), color: Color(red: 0.95, green: 0.34, blue: 0.46), size: size * 0.24)
        } else if mood == .danger {
            drawEmoteText(in: &context, text: "!", at: CGPoint(x: origin.x + size * 0.32, y: origin.y - size * 0.44), color: .red, size: size * 0.26)
        }
    }

    /// Pip the Songbird — plump Wingspan-style turquoise & coral songbird that puffs into a cozy borb,
    /// flutters wings on combos, and sings floating musical notes!
    private static func drawPipSongbird(
        in context: inout GraphicsContext,
        origin: CGPoint,
        size: CGFloat,
        mood: CompanionMood,
        look: CGPoint,
        time: Double
    ) {
        let teal = Color(red: 0.16, green: 0.56, blue: 0.78)
        let tealDeep = Color(red: 0.08, green: 0.32, blue: 0.54)
        let coral = Color(red: 0.95, green: 0.48, blue: 0.32)
        let cream = Color(red: 0.98, green: 0.94, blue: 0.86)
        let amber = Color(red: 0.94, green: 0.70, blue: 0.24)
        let ink = Color(red: 0.14, green: 0.14, blue: 0.18)

        // Tail feathers
        var tail = Path()
        tail.move(to: CGPoint(x: origin.x - size * 0.16, y: origin.y + size * 0.12))
        tail.addLine(to: CGPoint(x: origin.x - size * 0.46, y: origin.y + size * 0.26))
        tail.addLine(to: CGPoint(x: origin.x - size * 0.38, y: origin.y + size * 0.36))
        tail.addLine(to: CGPoint(x: origin.x - size * 0.08, y: origin.y + size * 0.24))
        tail.closeSubpath()
        context.fill(tail, with: .color(tealDeep))

        // Plump cozy "borb" body (puffs slightly rounder when idle!)
        let borbScale: CGFloat = (mood == .idle) ? 1.05 : 0.98
        let bodyR = size * 0.30 * borbScale
        let bodyRect = CGRect(x: origin.x - bodyR, y: origin.y - bodyR * 0.78, width: bodyR * 2.0, height: bodyR * 1.84)
        context.fill(
            Path(ellipseIn: bodyRect),
            with: .radialGradient(Gradient(colors: [teal, tealDeep]), center: CGPoint(x: origin.x, y: origin.y - bodyR * 0.4), startRadius: 2, endRadius: bodyR * 1.2)
        )

        // Warm coral breast + cream belly highlight
        let breastRect = CGRect(x: origin.x - bodyR * 0.46, y: origin.y - bodyR * 0.22, width: bodyR * 1.32, height: bodyR * 1.18)
        context.fill(Path(ellipseIn: breastRect), with: .color(coral))
        let bellyRect = CGRect(x: origin.x - bodyR * 0.26, y: origin.y + bodyR * 0.34, width: bodyR * 0.84, height: bodyR * 0.56)
        context.fill(Path(ellipseIn: bellyRect), with: .color(cream.opacity(0.85)))

        // Fluttering turquoise wing
        let flutter = (mood == .celebrate || mood == .victory || mood == .swap)
            ? CGFloat(sin(time * 18.0)) * size * 0.12
            : CGFloat(sin(time * 2.4)) * size * 0.02
        var wing = Path()
        wing.move(to: CGPoint(x: origin.x - bodyR * 0.68, y: origin.y - bodyR * 0.08))
        wing.addQuadCurve(
            to: CGPoint(x: origin.x + bodyR * 0.16, y: origin.y + bodyR * 0.36 - flutter),
            control: CGPoint(x: origin.x - bodyR * 0.35, y: origin.y + bodyR * 0.52 - flutter)
        )
        wing.addQuadCurve(
            to: CGPoint(x: origin.x - bodyR * 0.68, y: origin.y - bodyR * 0.08),
            control: CGPoint(x: origin.x - bodyR * 0.12, y: origin.y - bodyR * 0.22 - flutter)
        )
        context.fill(wing, with: .color(teal))
        context.stroke(wing, with: .color(.white.opacity(0.32)), lineWidth: 1.0)

        // Little feather crest on crown
        var crest = Path()
        crest.move(to: CGPoint(x: origin.x - bodyR * 0.10, y: origin.y - bodyR * 0.72))
        crest.addQuadCurve(
            to: CGPoint(x: origin.x - bodyR * 0.36, y: origin.y - bodyR * 1.06),
            control: CGPoint(x: origin.x - bodyR * 0.10, y: origin.y - bodyR * 0.98)
        )
        context.stroke(crest, with: .color(teal), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

        // Crisp amber beak pointing slightly toward aim
        var beak = Path()
        let bx = origin.x + bodyR * 0.82
        let by = origin.y - bodyR * 0.26 + look.y * 0.4
        beak.move(to: CGPoint(x: bx - 2, y: by - size * 0.06))
        beak.addLine(to: CGPoint(x: bx + size * 0.14, y: by))
        beak.addLine(to: CGPoint(x: bx - 2, y: by + size * 0.06))
        beak.closeSubpath()
        context.fill(beak, with: .color(amber))

        // Bright expressive bird eye
        let ex = origin.x + bodyR * 0.36 + look.x * 0.3
        let ey = origin.y - bodyR * 0.34 + look.y * 0.3
        let er = size * 0.065
        context.fill(Path(ellipseIn: CGRect(x: ex - er * 1.25, y: ey - er * 1.25, width: er * 2.5, height: er * 2.5)), with: .color(cream.opacity(0.85)))
        context.fill(Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2)), with: .color(ink))
        context.fill(Path(ellipseIn: CGRect(x: ex - er * 0.4, y: ey - er * 0.5, width: er * 0.5, height: er * 0.5)), with: .color(.white))

        // Floating musical notes on celebrate/victory/idle chirp!
        if mood == .celebrate || mood == .victory {
            drawEmoteText(in: &context, text: "♪ ♫", at: CGPoint(x: origin.x + size * 0.36, y: origin.y - size * 0.44), color: Color(red: 0.28, green: 0.72, blue: 0.96), size: size * 0.22)
        } else if mood == .danger {
            drawEmoteText(in: &context, text: "!", at: CGPoint(x: origin.x + size * 0.32, y: origin.y - size * 0.44), color: .red, size: size * 0.26)
        }
    }

    // MARK: - Botanical Helper Shapes

    private static func drawLeaf(
        in context: inout GraphicsContext,
        origin: CGPoint,
        angle: Double,
        length: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        let tip = CGPoint(x: origin.x + CGFloat(cos(angle)) * length, y: origin.y + CGFloat(sin(angle)) * length)
        let perpX = CGFloat(-sin(angle)) * width
        let perpY = CGFloat(cos(angle)) * width
        let mid = CGPoint(x: (origin.x + tip.x) * 0.5, y: (origin.y + tip.y) * 0.5)
        var leaf = Path()
        leaf.move(to: origin)
        leaf.addQuadCurve(to: tip, control: CGPoint(x: mid.x + perpX, y: mid.y + perpY))
        leaf.addQuadCurve(to: origin, control: CGPoint(x: mid.x - perpX, y: mid.y - perpY))
        context.fill(leaf, with: .color(color))
    }

    private static func drawBlossom(in context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        for i in 0..<5 {
            let a = Double(i) * (2.0 * .pi / 5.0) - .pi / 2.0
            let pc = CGPoint(x: center.x + CGFloat(cos(a)) * radius * 0.55, y: center.y + CGFloat(sin(a)) * radius * 0.55)
            let pr = radius * 0.46
            context.fill(Path(ellipseIn: CGRect(x: pc.x - pr, y: pc.y - pr, width: pr * 2, height: pr * 2)), with: .color(color))
        }
        let cr = radius * 0.24
        context.fill(Path(ellipseIn: CGRect(x: center.x - cr, y: center.y - cr, width: cr * 2, height: cr * 2)), with: .color(Color(red: 0.98, green: 0.84, blue: 0.38).opacity(0.85)))
    }

    private static func drawEmoteText(in context: inout GraphicsContext, text: String, at point: CGPoint, color: Color, size: CGFloat) {
        let label = Text(text)
            .font(.system(size: max(10, size), weight: .bold, design: .rounded))
            .foregroundColor(color)
        context.draw(label, at: point, anchor: .center)
    }
}

/// Reusable Wingspan specimen portrait view for any of the 18 collectible Sanctuary animals.
/// Hidden from VoiceOver by default unless `accessibilityLabel` is explicitly supplied.
struct AnimalPortraitView: View {
    let animal: SanctuaryAnimal
    let mood: CompanionMood
    let size: CGFloat
    var locked: Bool = false
    var accessibilityLabel: String? = nil

    var body: some View {
        let badge: String? = {
            if locked { return nil }
            switch mood {
            case .victory: return "★"
            case .celebrate: return "✨"
            case .danger: return "!"
            default: return nil
            }
        }()
        let content = ZStack(alignment: .topTrailing) {
            if let custom = ArtAssets.image(named: animal.assetName) {
                custom
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(1.24)
                    .frame(width: size, height: size)
                    .saturation(locked ? 0.0 : 1.0)
                    .contrast(locked ? 0.45 : 1.0)
                    .opacity(locked ? 0.32 : 1.0)
                    .clipShape(Circle())
                    .overlay {
                        if locked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: max(12, size * 0.28), weight: .semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityHidden(true)
            } else {
                CompanionPortraitView(world: animal.world, mood: locked ? .idle : mood, size: size)
                    .saturation(locked ? 0.0 : 1.0)
                    .opacity(locked ? 0.35 : 1.0)
            }

            if let badge {
                Text(badge)
                    .font(.system(size: max(9, size * 0.20), weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(mood == .danger ? Color.red : Color.orange, in: Capsule())
                    .offset(x: 2, y: -2)
                    .accessibilityHidden(true)
            }
        }

        if let accessibilityLabel {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
        } else {
            content
                .accessibilityHidden(true)
        }
    }
}

/// Reusable Wingspan specimen portrait view (uses custom PNG in `Resources/Art/` if supplied,
/// otherwise renders the crisp animated Canvas illustration).
/// Hidden from VoiceOver by default unless `accessibilityLabel` is explicitly supplied.
struct CompanionPortraitView: View {
    let world: WorldTheme
    let mood: CompanionMood
    let size: CGFloat
    var aimAngleRadians: Double = .pi * 0.5
    var accessibilityLabel: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let content = Group {
            if let custom = ArtAssets.image(named: world.companionAssetName) {
                let badge: String? = {
                    switch mood {
                    case .victory: return "★"
                    case .celebrate: return "✨"
                    case .danger: return "!"
                    default: return nil
                    }
                }()
                ZStack(alignment: .topTrailing) {
                    custom
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.24)
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                        .accessibilityHidden(true)
                    if let badge {
                        Text(badge)
                            .font(.system(size: max(9, size * 0.20), weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(mood == .danger ? Color.red : Color.orange, in: Capsule())
                            .offset(x: 2, y: -2)
                            .accessibilityHidden(true)
                    }
                }
            } else {
                Canvas { context, canvasSize in
                    let center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height * 0.56)
                    WingspanArtwork.drawCompanion(
                        in: &context,
                        world: world,
                        center: center,
                        size: min(canvasSize.width, canvasSize.height) * 0.92,
                        mood: mood,
                        aimAngleRadians: aimAngleRadians,
                        time: 0,
                        reduceMotion: reduceMotion
                    )
                }
                .frame(width: size, height: size)
            }
        }

        if let accessibilityLabel {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
        } else {
            content
                .accessibilityHidden(true)
        }
    }
}
