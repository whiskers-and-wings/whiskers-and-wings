import Foundation

/// Exact continuous ballistics, wall reflections, piercing Fireball motion, and 1-bounce aim guide raycast.
/// Both `computeAimGuide` and `stepProjectile` share the same analytic swept-circle time-of-impact solver so
/// predicted landing cells match actual shot physics identically across all frame rates.
public enum Ballistics {
    public static let minAngleDegrees: Double = 10.0
    public static let maxAngleDegrees: Double = 170.0
    public static let minAngleRadians: Double = minAngleDegrees * .pi / 180.0
    public static let maxAngleRadians: Double = maxAngleDegrees * .pi / 180.0
    public static let launchSpeed: Double = 62.0

    /// Slightly narrower than visual diameter so tight corridor bank shots thread cleanly.
    public static let collisionDiameter: Double = HexGrid.bubbleDiameter * 0.88
    public static let collisionDistanceSquared: Double = collisionDiameter * collisionDiameter
    /// Slightly wider burn corridor for piercing Fireball shots.
    public static let fireballDiameter: Double = HexGrid.bubbleDiameter * 0.98
    public static let fireballDistanceSquared: Double = fireballDiameter * fireballDiameter

    private enum SegmentImpact {
        case bubble(distance: Double, point: Point2D)
        case ceiling(distance: Double, point: Point2D)
        case leftWall(distance: Double, point: Point2D)
        case rightWall(distance: Double, point: Point2D)

        var distance: Double {
            switch self {
            case let .bubble(d, _), let .ceiling(d, _), let .leftWall(d, _), let .rightWall(d, _):
                return d
            }
        }
    }

    public static func clampAngle(radians: Double) -> Double {
        min(maxAngleRadians, max(minAngleRadians, radians))
    }

    /// Computes aim angle in `[minAngleRadians, maxAngleRadians]` where `0` is right,
    /// `pi/2` is straight up, and `pi` is left. Returns `nil` when `target` is in the
    /// pull-down cancel zone below the cannon.
    public static func aimAngle(from origin: Point2D, toward target: Point2D) -> Double? {
        let dx = target.x - origin.x
        let dy = origin.y - target.y // positive when pointing upward on screen (Y grows down)
        if dy < 0.35 {
            return nil
        }
        let raw = atan2(dy, dx)
        return clampAngle(radians: raw)
    }

    public static func velocity(forAngleRadians angle: Double, speed: Double = launchSpeed) -> Vector2D {
        let clamped = clampAngle(radians: angle)
        return Vector2D(dx: cos(clamped) * speed, dy: -sin(clamped) * speed)
    }

    /// Analytic raycast from `origin` along unit direction `(dirX, dirY)` against:
    /// - existing bubbles (circles of radius `collisionDiameter`, when `!piercing`),
    /// - ceiling (`y = ceilingStopY`),
    /// - left/right walls (`x = minX` and `x = maxX`).
    /// Tie-breaking precedence: bubble <= ceiling <= wall (prevents tunneling and phantom corner bounces).
    private static func nextSegmentImpact(
        origin: Point2D,
        dirX: Double,
        dirY: Double,
        minX: Double,
        maxX: Double,
        ceilingStopY: Double,
        centers: [Point2D],
        piercing: Bool
    ) -> SegmentImpact? {
        var bestCeilingDist = Double.infinity
        if origin.y <= ceilingStopY {
            bestCeilingDist = 0.0
        } else if dirY < -1e-12 {
            bestCeilingDist = max(0.0, (ceilingStopY - origin.y) / dirY)
        }

        var bestWallDist = Double.infinity
        var hitLeftWall = false
        if dirX < -1e-12 {
            bestWallDist = origin.x <= minX ? 0.0 : (minX - origin.x) / dirX
            hitLeftWall = true
        } else if dirX > 1e-12 {
            bestWallDist = origin.x >= maxX ? 0.0 : (maxX - origin.x) / dirX
            hitLeftWall = false
        }

        var bestBubbleDist = Double.infinity
        if !piercing {
            let radiusSq = collisionDistanceSquared
            for center in centers {
                let mx = origin.x - center.x
                let my = origin.y - center.y
                let c = mx * mx + my * my - radiusSq
                if c <= 0.0 {
                    bestBubbleDist = 0.0
                    break
                }
                let b = mx * dirX + my * dirY
                if b > 0.0 {
                    continue
                }
                let disc = b * b - c
                if disc < 0.0 {
                    continue
                }
                let t = max(0.0, -b - disc.squareRoot())
                if t < bestBubbleDist {
                    bestBubbleDist = t
                }
            }
        }

        let earliest = min(bestBubbleDist, min(bestCeilingDist, bestWallDist))
        guard earliest.isFinite else { return nil }

        if bestBubbleDist <= bestCeilingDist && bestBubbleDist <= bestWallDist {
            let hitX = max(minX, min(maxX, origin.x + dirX * bestBubbleDist))
            let hitY = max(ceilingStopY, origin.y + dirY * bestBubbleDist)
            return .bubble(distance: bestBubbleDist, point: Point2D(x: hitX, y: hitY))
        }

        if bestCeilingDist <= bestWallDist {
            let hitX = max(minX, min(maxX, origin.x + dirX * bestCeilingDist))
            return .ceiling(distance: bestCeilingDist, point: Point2D(x: hitX, y: ceilingStopY))
        }

        let wallX = hitLeftWall ? minX : maxX
        let wallY = max(ceilingStopY, origin.y + dirY * bestWallDist)
        if hitLeftWall {
            return .leftWall(distance: bestWallDist, point: Point2D(x: wallX, y: wallY))
        } else {
            return .rightWall(distance: bestWallDist, point: Point2D(x: wallX, y: wallY))
        }
    }

    /// Traces the projectile path from `origin` with up to `maxBounces` wall reflections,
    /// stopping on the first bubble hit (unless `piercing == true`), ceiling hit, or exceeding `maxBounces`.
    /// When `bubbleKind` is provided for a non-piercing shot, predicts the exact landing hex cell
    /// and any board cluster (`>= 3` match or bomb blast) it would trigger.
    public static func computeAimGuide(
        grid: HexGrid,
        origin: Point2D,
        angleRadians: Double,
        maxBounces: Int = 1,
        piercing: Bool = false,
        bubbleKind: BubbleKind? = nil
    ) -> AimGuide {
        let vel = velocity(forAngleRadians: angleRadians)
        let speed = hypot(vel.dx, vel.dy)
        var pos = origin
        var dirX = vel.dx / speed
        let dirY = vel.dy / speed
        var points: [Point2D] = [origin]
        var bounces = 0

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius
        let centers = piercing ? [] : grid.cells.keys.map { grid.center(for: $0) }

        func finish(hitPoint: Point2D?, hitBoardOrCeiling: Bool) -> AimGuide {
            if let hitPoint {
                points.append(hitPoint)
            }
            guard !piercing, hitBoardOrCeiling, let kind = bubbleKind, let terminal = points.last else {
                return AimGuide(points: points, bounced: bounces > 0)
            }
            let snapCoord = grid.nearestEmptyCoord(to: terminal)
            var matched = Set<HexCoord>()
            if let snapCoord {
                var previewGrid = grid
                previewGrid.set(kind, at: snapCoord)
                if kind == .bomb {
                    matched = previewGrid.bombBlastCoords(around: snapCoord).subtracting([snapCoord])
                } else {
                    let cluster = previewGrid.matchingCluster(from: snapCoord)
                    if !cluster.isEmpty {
                        matched = cluster.subtracting([snapCoord])
                    }
                }
            }
            return AimGuide(
                points: points,
                bounced: bounces > 0,
                predictedSnapCoord: snapCoord,
                predictedMatchCoords: matched
            )
        }

        let maxSegments = max(1, maxBounces + 2)
        for _ in 0..<maxSegments {
            guard let impact = nextSegmentImpact(
                origin: pos,
                dirX: dirX,
                dirY: dirY,
                minX: minX,
                maxX: maxX,
                ceilingStopY: ceilingStopY,
                centers: centers,
                piercing: piercing
            ) else {
                break
            }

            switch impact {
            case let .bubble(_, point), let .ceiling(_, point):
                return finish(hitPoint: point, hitBoardOrCeiling: true)

            case let .leftWall(_, point):
                points.append(point)
                if bounces >= maxBounces {
                    return finish(hitPoint: nil, hitBoardOrCeiling: false)
                }
                bounces += 1
                pos = point
                dirX = abs(dirX)

            case let .rightWall(_, point):
                points.append(point)
                if bounces >= maxBounces {
                    return finish(hitPoint: nil, hitBoardOrCeiling: false)
                }
                bounces += 1
                pos = point
                dirX = -abs(dirX)
            }
        }

        return finish(hitPoint: pos, hitBoardOrCeiling: false)
    }

    /// Advances an active normal/special projectile across `dt` seconds using the exact analytic
    /// swept-circle time-of-impact solver shared with `computeAimGuide`.
    /// Returns `true` when the projectile collides with the ceiling or an existing bubble.
    public static func stepProjectile(
        _ projectile: inout ActiveProjectile,
        grid: HexGrid,
        dt: Double
    ) -> Bool {
        projectile.bouncedOnLastStep = false
        projectile.newlyPiercedThisStep = []
        guard dt > 0 else { return false }

        let speed = hypot(projectile.velocity.dx, projectile.velocity.dy)
        guard speed > 1e-9 else { return false }

        var dirX = projectile.velocity.dx / speed
        let dirY = projectile.velocity.dy / speed

        let expectedPos = Point2D(
            x: projectile.segmentOrigin.x + dirX * projectile.segmentTraveled,
            y: projectile.segmentOrigin.y + dirY * projectile.segmentTraveled
        )
        if expectedPos.distanceSquared(to: projectile.position) > 1e-12 {
            projectile.segmentOrigin = projectile.position
            projectile.segmentTraveled = 0.0
        }

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius
        let centers = grid.cells.keys.map { grid.center(for: $0) }

        var remainingDistance = speed * dt
        let maxSegmentsPerStep = 32

        for _ in 0..<maxSegmentsPerStep {
            guard let impact = nextSegmentImpact(
                origin: projectile.segmentOrigin,
                dirX: dirX,
                dirY: dirY,
                minX: minX,
                maxX: maxX,
                ceilingStopY: ceilingStopY,
                centers: centers,
                piercing: false
            ) else {
                projectile.segmentTraveled += remainingDistance
                projectile.position = Point2D(
                    x: projectile.segmentOrigin.x + dirX * projectile.segmentTraveled,
                    y: projectile.segmentOrigin.y + dirY * projectile.segmentTraveled
                )
                return false
            }

            let distToImpact = max(0.0, impact.distance - projectile.segmentTraveled)
            if remainingDistance < distToImpact {
                projectile.segmentTraveled += remainingDistance
                projectile.position = Point2D(
                    x: max(minX, min(maxX, projectile.segmentOrigin.x + dirX * projectile.segmentTraveled)),
                    y: max(ceilingStopY, projectile.segmentOrigin.y + dirY * projectile.segmentTraveled)
                )
                return false
            }

            remainingDistance -= distToImpact
            switch impact {
            case let .bubble(_, point), let .ceiling(_, point):
                projectile.position = point
                projectile.segmentTraveled = impact.distance
                return true

            case let .leftWall(_, point):
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
                projectile.velocity.dx = abs(projectile.velocity.dx)
                dirX = projectile.velocity.dx / speed
                projectile.segmentOrigin = point
                projectile.segmentTraveled = 0.0
                projectile.position = point

            case let .rightWall(_, point):
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                dirX = projectile.velocity.dx / speed
                projectile.segmentOrigin = point
                projectile.segmentTraveled = 0.0
                projectile.position = point
            }

            if remainingDistance <= 1e-12 {
                return false
            }
        }

        return false
    }

    /// Advances a piercing Fireball projectile using analytic wall/ceiling reflections and exact
    /// swept segment-vs-circle intersection, collecting every bubble coord intersected along `dt`.
    /// Returns `(hitCoords, reachedCeiling)`.
    public static func stepFireball(
        _ projectile: inout ActiveProjectile,
        grid: HexGrid,
        dt: Double
    ) -> (hitCoords: [HexCoord], reachedCeiling: Bool) {
        projectile.bouncedOnLastStep = false
        guard dt > 0 else { return ([], false) }

        let speed = hypot(projectile.velocity.dx, projectile.velocity.dy)
        guard speed > 1e-9 else { return ([], false) }

        var dirX = projectile.velocity.dx / speed
        let dirY = projectile.velocity.dy / speed

        let expectedPos = Point2D(
            x: projectile.segmentOrigin.x + dirX * projectile.segmentTraveled,
            y: projectile.segmentOrigin.y + dirY * projectile.segmentTraveled
        )
        if expectedPos.distanceSquared(to: projectile.position) > 1e-12 {
            projectile.segmentOrigin = projectile.position
            projectile.segmentTraveled = 0.0
        }

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius

        var hitSet = Set<HexCoord>()
        let cellEntries: [(coord: HexCoord, center: Point2D)] = grid.cells.keys.map { ($0, grid.center(for: $0)) }

        func collectPierced(
            segOrigin: Point2D,
            unitX: Double,
            unitY: Double,
            tStart: Double,
            tEnd: Double
        ) {
            let lo = min(tStart, tEnd)
            let hi = max(tStart, tEnd)
            for entry in cellEntries where !hitSet.contains(entry.coord) {
                let dx = entry.center.x - segOrigin.x
                let dy = entry.center.y - segOrigin.y
                let proj = max(lo, min(hi, dx * unitX + dy * unitY))
                let closestX = segOrigin.x + unitX * proj
                let closestY = segOrigin.y + unitY * proj
                let diffX = entry.center.x - closestX
                let diffY = entry.center.y - closestY
                if diffX * diffX + diffY * diffY <= fireballDistanceSquared {
                    hitSet.insert(entry.coord)
                }
            }
        }

        var remainingDistance = speed * dt
        let maxSegmentsPerStep = 32

        for _ in 0..<maxSegmentsPerStep {
            let tStart = projectile.segmentTraveled
            guard let impact = nextSegmentImpact(
                origin: projectile.segmentOrigin,
                dirX: dirX,
                dirY: dirY,
                minX: minX,
                maxX: maxX,
                ceilingStopY: ceilingStopY,
                centers: [],
                piercing: true
            ) else {
                let tEnd = tStart + remainingDistance
                collectPierced(segOrigin: projectile.segmentOrigin, unitX: dirX, unitY: dirY, tStart: tStart, tEnd: tEnd)
                projectile.segmentTraveled = tEnd
                projectile.position = Point2D(
                    x: projectile.segmentOrigin.x + dirX * projectile.segmentTraveled,
                    y: projectile.segmentOrigin.y + dirY * projectile.segmentTraveled
                )
                return (hitSet.sorted(), false)
            }

            let distToImpact = max(0.0, impact.distance - tStart)
            if remainingDistance < distToImpact {
                let tEnd = tStart + remainingDistance
                collectPierced(segOrigin: projectile.segmentOrigin, unitX: dirX, unitY: dirY, tStart: tStart, tEnd: tEnd)
                projectile.segmentTraveled = tEnd
                projectile.position = Point2D(
                    x: max(minX, min(maxX, projectile.segmentOrigin.x + dirX * projectile.segmentTraveled)),
                    y: max(ceilingStopY, projectile.segmentOrigin.y + dirY * projectile.segmentTraveled)
                )
                return (hitSet.sorted(), false)
            }

            collectPierced(segOrigin: projectile.segmentOrigin, unitX: dirX, unitY: dirY, tStart: tStart, tEnd: impact.distance)
            remainingDistance -= distToImpact

            switch impact {
            case let .ceiling(_, point), let .bubble(_, point):
                projectile.position = point
                projectile.segmentTraveled = impact.distance
                return (hitSet.sorted(), true)

            case let .leftWall(_, point):
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
                projectile.velocity.dx = abs(projectile.velocity.dx)
                dirX = projectile.velocity.dx / speed
                projectile.segmentOrigin = point
                projectile.segmentTraveled = 0.0
                projectile.position = point

            case let .rightWall(_, point):
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                dirX = projectile.velocity.dx / speed
                projectile.segmentOrigin = point
                projectile.segmentTraveled = 0.0
                projectile.position = point
            }

            if remainingDistance <= 1e-12 {
                return (hitSet.sorted(), false)
            }
        }

        return (hitSet.sorted(), false)
    }
}
