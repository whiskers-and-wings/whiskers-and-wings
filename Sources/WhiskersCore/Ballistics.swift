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
    public static func computeAimGuide(
        grid: HexGrid,
        origin: Point2D,
        angleRadians: Double,
        maxBounces: Int = 1,
        piercing: Bool = false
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
                points.append(hit)
                return AimGuide(points: points, bounced: bounces > 0)
            }

            var segmentOrigin = pos
            if let wFrac = leftWallFrac {
                let wallPoint = Point2D(x: minX, y: pos.y + (nextY - pos.y) * wFrac)
                points.append(wallPoint)
                if bounces >= maxBounces {
                    return AimGuide(points: points, bounced: bounces > 0)
                }
                bounces += 1
                dirX = abs(dirX)
                nextX = 2.0 * minX - nextX
                segmentOrigin = wallPoint
            } else if let wFrac = rightWallFrac {
                let wallPoint = Point2D(x: maxX, y: pos.y + (nextY - pos.y) * wFrac)
                points.append(wallPoint)
                if bounces >= maxBounces {
                    return AimGuide(points: points, bounced: bounces > 0)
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
                points.append(hit)
                return AimGuide(points: points, bounced: bounces > 0)
            }

            let candidate = Point2D(x: nextX, y: nextY)
            if !piercing && centers.contains(where: { $0.distanceSquared(to: candidate) <= collisionDistanceSquared }) {
                points.append(candidate)
                return AimGuide(points: points, bounced: bounces > 0)
            }
            pos = candidate
        }

        points.append(pos)
        return AimGuide(points: points, bounced: bounces > 0)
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
            var nx = projectile.position.x + projectile.velocity.dx * subDt
            let ny = projectile.position.y + projectile.velocity.dy * subDt

            if nx < minX {
                nx = 2.0 * minX - nx
                projectile.velocity.dx = abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
            } else if nx > maxX {
                nx = 2.0 * maxX - nx
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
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
            var nx = projectile.position.x + projectile.velocity.dx * subDt
            let ny = projectile.position.y + projectile.velocity.dy * subDt

            if nx < minX {
                nx = 2.0 * minX - nx
                projectile.velocity.dx = abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
            } else if nx > maxX {
                nx = 2.0 * maxX - nx
                projectile.velocity.dx = -abs(projectile.velocity.dx)
                projectile.bouncedOnLastStep = true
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
