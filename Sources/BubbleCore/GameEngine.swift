import Foundation

/// Pure deterministic Bubble Shooter state machine for both Curated Puzzle and Endless Arcade modes.
public struct GameEngine: Equatable, Sendable {
    public static let endlessMissesPerRowPush = 5
    public static let endlessInitialRows = 11
    public static let endlessSpecialProbability = 0.08

    public let mode: GameMode
    public private(set) var status: GameStatus
    public private(set) var grid: HexGrid
    public private(set) var rng: DeterministicRNG
    public private(set) var currentBubble: BubbleKind
    public private(set) var nextBubble: BubbleKind
    public private(set) var activeProjectile: ActiveProjectile?
    public private(set) var aimAngleRadians: Double
    public private(set) var score: Int
    public private(set) var comboCount: Int
    public private(set) var shotsFired: Int
    public private(set) var shotsUntilCeilingDrop: Int
    public private(set) var missesUntilRowPush: Int
    public private(set) var poppedCount: Int
    public private(set) var droppedCount: Int
    public private(set) var endlessRowsPushed: Int
    public private(set) var lastResolution: ShotResolution?
    public let stageDefinition: StageDefinition?

    public var worldTheme: WorldTheme {
        stageDefinition?.world ?? .coastalGlass
    }

    public init(stageId: Int, seed: UInt64? = nil) {
        let stage = StageCatalog.stage(id: stageId) ?? StageCatalog.stages[0]
        let resolvedSeed = seed ?? (0x57A6_E000_0000_0000 ^ UInt64(stage.id) &* 0x9E37_79B9_7F4A_7C15)
        self.mode = .puzzle(stageId: stage.id)
        self.stageDefinition = stage
        self.status = .ready
        self.grid = HexGrid(parityOffset: stage.initialParity, ceilingDropOffset: 0, cells: stage.layout)
        self.rng = DeterministicRNG(seed: resolvedSeed)
        self.aimAngleRadians = .pi * 0.5
        self.score = 0
        self.comboCount = 0
        self.shotsFired = 0
        self.shotsUntilCeilingDrop = stage.shotsPerCeilingDrop
        self.missesUntilRowPush = 0
        self.poppedCount = 0
        self.droppedCount = 0
        self.endlessRowsPushed = 0
        self.activeProjectile = nil
        self.lastResolution = nil

        // Placeholder values replaced immediately by deterministic draw below.
        self.currentBubble = .color(.red)
        self.nextBubble = .color(.blue)
        self.currentBubble = drawNextBubble(allowSpecial: false)
        self.nextBubble = drawNextBubble(allowSpecial: stage.allowSpecials)
    }

    public init(endlessSeed: UInt64) {
        self.mode = .endless(seed: endlessSeed)
        self.stageDefinition = nil
        self.status = .ready
        self.grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0)
        self.rng = DeterministicRNG(seed: endlessSeed)
        self.aimAngleRadians = .pi * 0.5
        self.score = 0
        self.comboCount = 0
        self.shotsFired = 0
        self.shotsUntilCeilingDrop = 0
        self.missesUntilRowPush = Self.endlessMissesPerRowPush
        self.poppedCount = 0
        self.droppedCount = 0
        self.endlessRowsPushed = 0
        self.activeProjectile = nil
        self.lastResolution = nil

        // Seed initial Endless board with clustered, playable 5-color rows.
        let initialColors: [BubbleColor] = [.red, .blue, .green, .yellow, .purple]
        for row in 0..<Self.endlessInitialRows {
            let cols = grid.columnCount(forRow: row)
            var previousColor: BubbleColor?
            for col in 0..<cols {
                let color: BubbleColor
                if let prev = previousColor, rng.nextInt(upperBound: 100) < 35 {
                    color = prev
                } else {
                    color = initialColors[rng.nextInt(upperBound: initialColors.count)]
                }
                grid.set(.color(color), at: HexCoord(row: row, col: col))
                previousColor = color
            }
        }

        self.currentBubble = .color(.red)
        self.nextBubble = .color(.blue)
        self.currentBubble = drawNextBubble(allowSpecial: false)
        self.nextBubble = drawNextBubble(allowSpecial: true)
    }

    public mutating func setAimAngle(_ radians: Double) {
        aimAngleRadians = Ballistics.clampAngle(radians: radians)
    }

    public func aimGuide() -> AimGuide {
        Ballistics.computeAimGuide(
            grid: grid,
            origin: HexGrid.launcherOrigin,
            angleRadians: aimAngleRadians,
            maxBounces: 1
        )
    }

    @discardableResult
    public mutating func swapBubbles() -> Bool {
        guard status == .ready else { return false }
        swap(&currentBubble, &nextBubble)
        return true
    }

    @discardableResult
    public mutating func fire() -> Bool {
        guard status == .ready else { return false }
        let velocity = Ballistics.velocity(forAngleRadians: aimAngleRadians)
        activeProjectile = ActiveProjectile(
            position: HexGrid.launcherOrigin,
            velocity: velocity,
            kind: currentBubble
        )
        status = .firing
        shotsFired += 1
        return true
    }

    /// Advances the active shot by `dt` seconds. Returns a `ShotResolution` on the frame
    /// the projectile settles, or `nil` while still in flight / idle.
    @discardableResult
    public mutating func step(dt: Double) -> ShotResolution? {
        guard status == .firing, var projectile = activeProjectile else { return nil }
        let collided = Ballistics.stepProjectile(&projectile, grid: grid, dt: dt)
        if !collided {
            activeProjectile = projectile
            return nil
        }

        activeProjectile = nil
        let resolution = settle(projectile: projectile)
        lastResolution = resolution
        return resolution
    }

    private mutating func settle(projectile: ActiveProjectile) -> ShotResolution {
        let snapCoord = grid.nearestEmptyCoord(to: projectile.position)
            ?? HexCoord(row: 0, col: min(grid.columnCount(forRow: 0) - 1, max(0, Int(projectile.position.x / HexGrid.bubbleDiameter))))
        let snapPosition = grid.center(for: snapCoord)
        grid.set(projectile.kind, at: snapCoord)

        var poppedPlacements: [BubblePlacement] = []
        var droppedPlacements: [BubblePlacement] = []
        var bombDetonated = false

        if projectile.kind == .bomb {
            bombDetonated = true
            let blasted = grid.bombBlastCoords(around: snapCoord).sorted()
            for coord in blasted {
                if let kind = grid.remove(at: coord) {
                    poppedPlacements.append(BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord)))
                }
            }
        } else {
            let matched = grid.matchingCluster(from: snapCoord).sorted()
            if !matched.isEmpty {
                for coord in matched {
                    if let kind = grid.remove(at: coord) {
                        poppedPlacements.append(BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord)))
                    }
                }
            }
        }

        if !poppedPlacements.isEmpty {
            let floating = grid.floatingCoords().sorted()
            for coord in floating {
                if let kind = grid.remove(at: coord) {
                    droppedPlacements.append(BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord)))
                }
            }
        }

        let didPop = !poppedPlacements.isEmpty
        if didPop {
            comboCount += 1
        } else {
            comboCount = 0
        }

        let multiplier = Self.comboMultiplier(forCombo: max(1, comboCount))
        let basePopScore = Int((Double(poppedPlacements.count * 10) * multiplier).rounded())
        let dropBonus = Self.dropBonus(forDroppedCount: droppedPlacements.count)
        let scoreAwarded = basePopScore + dropBonus

        score += scoreAwarded
        poppedCount += poppedPlacements.count
        droppedCount += droppedPlacements.count

        var ceilingDropped = false
        var endlessRowPushed = false

        if grid.cells.isEmpty {
            switch mode {
            case .puzzle:
                // Stage clear efficiency bonus
                if let stage = stageDefinition {
                    let savedShots = max(0, stage.parShots - shotsFired)
                    score += 500 + savedShots * 50
                }
                status = .won
            case .endless:
                // Clearing the entire board in Endless awards a clear bonus and immediately pushes 3 fresh rows!
                score += 1000
                for _ in 0..<3 {
                    grid.pushTopRow(generateEndlessRow())
                    endlessRowsPushed += 1
                }
                endlessRowPushed = true
                missesUntilRowPush = Self.endlessMissesPerRowPush
                status = .ready
            }
        } else {
            switch mode {
            case .puzzle:
                shotsUntilCeilingDrop -= 1
                if shotsUntilCeilingDrop <= 0 {
                    grid.ceilingDropOffset += 1
                    ceilingDropped = true
                    shotsUntilCeilingDrop = stageDefinition?.shotsPerCeilingDrop ?? 8
                }
            case .endless:
                if !didPop {
                    missesUntilRowPush -= 1
                    if missesUntilRowPush <= 0 {
                        grid.pushTopRow(generateEndlessRow())
                        endlessRowsPushed += 1
                        endlessRowPushed = true
                        missesUntilRowPush = Self.endlessMissesPerRowPush
                    }
                } else {
                    missesUntilRowPush = Self.endlessMissesPerRowPush
                }
            }

            if grid.hasReachedDangerLine() {
                status = .lost
            } else {
                status = .ready
            }
        }

        if status == .ready {
            advanceQueue()
        }

        return ShotResolution(
            snappedCoord: snapCoord,
            snappedKind: projectile.kind,
            snappedPosition: snapPosition,
            bombDetonated: bombDetonated,
            popped: poppedPlacements,
            dropped: droppedPlacements,
            scoreAwarded: scoreAwarded,
            dropBonus: dropBonus,
            comboCount: comboCount,
            ceilingDropped: ceilingDropped,
            endlessRowPushed: endlessRowPushed,
            statusAfterShot: status
        )
    }

    private mutating func advanceQueue() {
        let remaining = grid.remainingColors()
        currentBubble = nextBubble
        // If a queued regular color was completely eliminated from the board, refresh it cleanly
        // so the player isn't stuck holding dead colors on an almost-clear Puzzle stage.
        if case let .color(color) = currentBubble, !remaining.isEmpty, !remaining.contains(color) {
            currentBubble = .color(remaining[rng.nextInt(upperBound: remaining.count)])
        }

        let specialsAllowed: Bool
        switch mode {
        case .puzzle:
            specialsAllowed = stageDefinition?.allowSpecials ?? false
        case .endless:
            specialsAllowed = true
        }
        nextBubble = drawNextBubble(allowSpecial: specialsAllowed)
    }

    private mutating func drawNextBubble(allowSpecial: Bool) -> BubbleKind {
        let prob: Double
        switch mode {
        case .puzzle:
            prob = allowSpecial ? (stageDefinition?.specialProbability ?? 0.0) : 0.0
        case .endless:
            prob = allowSpecial ? Self.endlessSpecialProbability : 0.0
        }

        if prob > 0 {
            let roll = Double(rng.nextInt(upperBound: 10_000)) / 10_000.0
            if roll < prob {
                return rng.nextInt(upperBound: 2) == 0 ? .rainbow : .bomb
            }
        }

        let candidates = activeColorPool()
        let color = candidates[rng.nextInt(upperBound: candidates.count)]
        return .color(color)
    }

    private func activeColorPool() -> [BubbleColor] {
        let remaining = grid.remainingColors()
        if !remaining.isEmpty {
            return remaining
        }
        if let palette = stageDefinition?.palette, !palette.isEmpty {
            return palette
        }
        return BubbleColor.allCases
    }

    private mutating func generateEndlessRow() -> [BubbleKind] {
        // Gradually introduce the 6th color after 4 row pushes for rising Endless tension.
        let activePalette: [BubbleColor] = endlessRowsPushed >= 4
            ? BubbleColor.allCases
            : [.red, .blue, .green, .yellow, .purple]
        let nextParity = grid.parityOffset ^ 1
        let colCount = (nextParity == 1) ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
        var row: [BubbleKind] = []
        row.reserveCapacity(colCount)
        var previous: BubbleColor?

        for _ in 0..<colCount {
            let color: BubbleColor
            if let prev = previous, rng.nextInt(upperBound: 100) < 32 {
                color = prev
            } else {
                color = activePalette[rng.nextInt(upperBound: activePalette.count)]
            }
            row.append(.color(color))
            previous = color
        }
        return row
    }

    public func starsForCurrentPuzzle() -> Int {
        guard status == .won, let stage = stageDefinition else { return 0 }
        if shotsFired <= stage.parShots {
            return 3
        } else if shotsFired <= stage.parShots + 5 {
            return 2
        }
        return 1
    }

    public static func dropBonus(forDroppedCount count: Int) -> Int {
        guard count > 0 else { return 0 }
        let shift = min(count - 1, 10) // capped at 2^10 = 1024 to prevent overflow
        return 20 * (1 << shift)
    }

    public static func comboMultiplier(forCombo combo: Int) -> Double {
        let clamped = max(1, combo)
        return 1.0 + Double(min(clamped - 1, 5)) * 0.5
    }
}
