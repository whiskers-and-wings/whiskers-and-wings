import Foundation

/// Exact continuous ballistics, wall reflections, piercing Fireball motion, and 1-bounce aim guide raycast.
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
    private static let maxSubstepDistance: Double = 0.12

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
        let clamped = clampAngle(radians: angleRadians)
        var pos = origin
        var dirX = cos(clamped)
        let dirY = -sin(clamped)
        var points: [Point2D] = [origin]
        var bounces = 0

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius
        let centers = piercing ? [] : grid.cells.keys.map { grid.center(for: $0) }

        let stepDist = 0.08
        let maxSteps = 1800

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

        for _ in 0..<maxSteps {
            var nextX = pos.x + dirX * stepDist
            let nextY = pos.y + dirY * stepDist

            // Check whether a ceiling hit happens before any wall hit on this step.
            let ceilingFrac: Double? = (nextY <= ceilingStopY && nextY < pos.y)
                ? max(0.0, min(1.0, (ceilingStopY - pos.y) / (nextY - pos.y)))
                : nil
            let leftWallFrac: Double? = (nextX <= minX && nextX < pos.x)
                ? max(0.0, min(1.0, (minX - pos.x) / (nextX - pos.x)))
                : nil
            let rightWallFrac: Double? = (nextX >= maxX && nextX > pos.x)
                ? max(0.0, min(1.0, (maxX - pos.x) / (nextX - pos.x)))
                : nil
            let wallFrac = leftWallFrac ?? rightWallFrac

            if let cFrac = ceilingFrac, (wallFrac == nil || cFrac <= wallFrac!) {
                let hit = Point2D(x: pos.x + (nextX - pos.x) * cFrac, y: ceilingStopY)
                return finish(hitPoint: hit, hitBoardOrCeiling: true)
            }

            var segmentOrigin = pos
            if let wFrac = leftWallFrac {
                let wallPoint = Point2D(x: minX, y: pos.y + (nextY - pos.y) * wFrac)
                points.append(wallPoint)
                if bounces >= maxBounces {
                    return finish(hitPoint: nil, hitBoardOrCeiling: false)
                }
                bounces += 1
                dirX = abs(dirX)
                nextX = 2.0 * minX - nextX
                segmentOrigin = wallPoint
            } else if let wFrac = rightWallFrac {
                let wallPoint = Point2D(x: maxX, y: pos.y + (nextY - pos.y) * wFrac)
                points.append(wallPoint)
                if bounces >= maxBounces {
                    return finish(hitPoint: nil, hitBoardOrCeiling: false)
                }
                bounces += 1
                dirX = -abs(dirX)
                nextX = 2.0 * maxX - nextX
                segmentOrigin = wallPoint
            }

            if nextY <= ceilingStopY {
                let denom = nextY - segmentOrigin.y
                let frac = abs(denom) < 1e-12 ? 1.0 : max(0.0, min(1.0, (ceilingStopY - segmentOrigin.y) / denom))
                let hit = Point2D(x: segmentOrigin.x + (nextX - segmentOrigin.x) * frac, y: ceilingStopY)
                return finish(hitPoint: hit, hitBoardOrCeiling: true)
            }

            let candidate = Point2D(x: nextX, y: nextY)
            if !piercing && centers.contains(where: { $0.distanceSquared(to: candidate) <= collisionDistanceSquared }) {
                return finish(hitPoint: candidate, hitBoardOrCeiling: true)
            }
            pos = candidate
        }

        return finish(hitPoint: pos, hitBoardOrCeiling: false)
    }

    /// Advances an active normal/special projectile across `dt` seconds using substeps to prevent tunneling.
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

        let totalDistance = speed * dt
        let substeps = max(1, Int(ceil(totalDistance / maxSubstepDistance)))
        let subDt = dt / Double(substeps)

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius
        let centers = grid.cells.keys.map { grid.center(for: $0) }

        for _ in 0..<substeps {
            let prevX = projectile.position.x
            let prevY = projectile.position.y
            var nx = prevX + projectile.velocity.dx * subDt
            let ny = prevY + projectile.velocity.dy * subDt

            // Check whether ceiling hit occurs before wall reflection within this substep (matches computeAimGuide).
            let ceilingFrac: Double? = (ny <= ceilingStopY && ny < prevY)
                ? max(0.0, min(1.0, (ceilingStopY - prevY) / (ny - prevY)))
                : nil
            let leftWallFrac: Double? = (nx < minX && nx < prevX)
                ? max(0.0, min(1.0, (minX - prevX) / (nx - prevX)))
                : nil
            let rightWallFrac: Double? = (nx > maxX && nx > prevX)
                ? max(0.0, min(1.0, (maxX - prevX) / (nx - prevX)))
                : nil
            let wallFrac = leftWallFrac ?? rightWallFrac

            if let cFrac = ceilingFrac, (wallFrac == nil || cFrac <= wallFrac!) {
                let hitX = max(minX, min(maxX, prevX + (nx - prevX) * cFrac))
                projectile.position = Point2D(x: hitX, y: ceilingStopY)
                return true
            }

            if nx < minX {
                nx = 2.0 * minX - nx
                projectile.velocity.dx = abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
            } else if nx > maxX {
                nx = 2.0 * maxX - nx
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
            }

            if ny <= ceilingStopY {
                projectile.position = Point2D(x: nx, y: ceilingStopY)
                return true
            }

            let nextPos = Point2D(x: nx, y: ny)
            if centers.contains(where: { $0.distanceSquared(to: nextPos) <= collisionDistanceSquared }) {
                projectile.position = nextPos
                return true
            }

            projectile.position = nextPos
        }

        return false
    }

    /// Advances a piercing Fireball projectile, collecting every bubble coord intersected along `dt`.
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

        let totalDistance = speed * dt
        let substeps = max(1, Int(ceil(totalDistance / maxSubstepDistance)))
        let subDt = dt / Double(substeps)

        let minX = HexGrid.bubbleRadius
        let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
        let ceilingStopY = grid.ceilingY() + HexGrid.bubbleRadius

        var hitSet = Set<HexCoord>()
        let cellEntries: [(coord: HexCoord, center: Point2D)] = grid.cells.keys.map { ($0, grid.center(for: $0)) }

        for _ in 0..<substeps {
            let prevX = projectile.position.x
            let prevY = projectile.position.y
            var nx = prevX + projectile.velocity.dx * subDt
            let ny = prevY + projectile.velocity.dy * subDt

            let ceilingFrac: Double? = (ny <= ceilingStopY && ny < prevY)
                ? max(0.0, min(1.0, (ceilingStopY - prevY) / (ny - prevY)))
                : nil
            let leftWallFrac: Double? = (nx < minX && nx < prevX)
                ? max(0.0, min(1.0, (minX - prevX) / (nx - prevX)))
                : nil
            let rightWallFrac: Double? = (nx > maxX && nx > prevX)
                ? max(0.0, min(1.0, (maxX - prevX) / (nx - prevX)))
                : nil
            let wallFrac = leftWallFrac ?? rightWallFrac

            if let cFrac = ceilingFrac, (wallFrac == nil || cFrac <= wallFrac!) {
                let hitX = max(minX, min(maxX, prevX + (nx - prevX) * cFrac))
                let hitPos = Point2D(x: hitX, y: ceilingStopY)
                for entry in cellEntries where !hitSet.contains(entry.coord) {
                    if entry.center.distanceSquared(to: hitPos) <= fireballDistanceSquared {
                        hitSet.insert(entry.coord)
                    }
                }
                projectile.position = hitPos
                return (hitSet.sorted(), true)
            }

            if nx < minX {
                nx = 2.0 * minX - nx
                projectile.velocity.dx = abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
            } else if nx > maxX {
                nx = 2.0 * maxX - nx
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
                projectile.bouncedDuringFlight = true
            }

            let nextPos = Point2D(x: nx, y: max(ceilingStopY, ny))
            for entry in cellEntries where !hitSet.contains(entry.coord) {
                if entry.center.distanceSquared(to: nextPos) <= fireballDistanceSquared {
                    hitSet.insert(entry.coord)
                }
            }
            projectile.position = nextPos

            if ny <= ceilingStopY {
                return (hitSet.sorted(), true)
            }
        }

        return (hitSet.sorted(), false)
    }
}
