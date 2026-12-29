import Foundation

/// Tall 11-column alternating hex grid (`11` bubbles on unshifted rows, `10` on shifted rows)
/// with 15 visible playable rows above the danger line (and camera scrolling for 18–24 row tall stages)
/// and 5 floor scoring buckets along the bottom.
public struct HexGrid: Equatable, Sendable, Codable {
    public static let evenRowColumns = 11
    public static let oddRowColumns = 10
    public static let bubbleRadius: Double = 1.0
    public static let bubbleDiameter: Double = 2.0
    public static let rowHeight: Double = 3.0.squareRoot() * bubbleRadius
    public static let boardWidth: Double = Double(evenRowColumns) * bubbleDiameter
    public static let dangerRow: Int = 15
    public static let targetBottomVisibleRow: Int = 9
    public static let dangerLineY: Double = Double(dangerRow) * rowHeight
    public static let launcherOrigin = Point2D(x: boardWidth * 0.5, y: dangerLineY + 2.7)
    public static let bucketTopY: Double = dangerLineY + 4.8
    public static let boardHeight: Double = dangerLineY + 6.4

    public static let bucketValues: [Int] = [50, 100, 250, 100, 50]
    public static let bucketCount: Int = bucketValues.count

    /// Row `r` is short (10 cols, shifted +radius) iff `(r + parityOffset) % 2 == 1`.
    public var parityOffset: Int
    /// Visual row offset lowered by Puzzle/Daily mode's descending solid ceiling.
    public var ceilingDropOffset: Int
    public private(set) var cells: [HexCoord: BubbleKind]

    public init(parityOffset: Int = 0, ceilingDropOffset: Int = 0, cells: [HexCoord: BubbleKind] = [:]) {
        self.parityOffset = parityOffset & 1
        self.ceilingDropOffset = max(0, ceilingDropOffset)
        self.cells = cells
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawParity = try c.decode(Int.self, forKey: .parityOffset)
        let rawCeiling = try c.decode(Int.self, forKey: .ceilingDropOffset)
        let rawCells = try c.decode([HexCoord: BubbleKind].self, forKey: .cells)
        let parity = rawParity & 1
        guard rawCeiling >= 0, rawCeiling <= SaveBounds.maxCeilingDropOffset else {
            throw DecodingError.dataCorruptedError(forKey: .ceilingDropOffset, in: c, debugDescription: "Out-of-range ceilingDropOffset")
        }
        var validated: [HexCoord: BubbleKind] = [:]
        validated.reserveCapacity(rawCells.count)
        for (coord, kind) in rawCells {
            guard coord.row >= 0, coord.row <= SaveBounds.maxGridRow else {
                throw DecodingError.dataCorruptedError(forKey: .cells, in: c, debugDescription: "Out-of-range row \(coord)")
            }
            let maxCols = (((coord.row + parity) & 1) == 1) ? Self.oddRowColumns : Self.evenRowColumns
            guard coord.col >= 0, coord.col < maxCols else {
                throw DecodingError.dataCorruptedError(forKey: .cells, in: c, debugDescription: "Invalid HexCoord \(coord)")
            }
            validated[coord] = kind.sanitizedForSave()
        }
        self.parityOffset = parity
        self.ceilingDropOffset = rawCeiling
        self.cells = validated
    }

    public static func bucketIndex(forX x: Double) -> Int {
        let clamped = min(boardWidth - 1e-6, max(0.0, x))
        let width = boardWidth / Double(bucketCount)
        return min(bucketCount - 1, max(0, Int(clamped / width)))
    }

    public static func bucketBonus(forX x: Double) -> Int {
        bucketValues[bucketIndex(forX: x)]
    }

    public static func bucketCenterX(forIndex index: Int) -> Double {
        let clamped = min(bucketCount - 1, max(0, index))
        let width = boardWidth / Double(bucketCount)
        return (Double(clamped) + 0.5) * width
    }

    public func isShortRow(_ row: Int) -> Bool {
        guard row >= 0, row <= SaveBounds.maxGridRow else { return false }
        return ((row + parityOffset) & 1) == 1
    }

    public func columnCount(forRow row: Int) -> Int {
        isShortRow(row) ? Self.oddRowColumns : Self.evenRowColumns
    }

    public func isValidCoord(_ coord: HexCoord) -> Bool {
        coord.row >= 0 && coord.row <= SaveBounds.maxGridRow && coord.col >= 0 && coord.col < columnCount(forRow: coord.row)
    }

    /// Returns centers of all bubbles that physically collide with incoming projectiles.
    /// Phased Ghost bubbles remain in `cells` (preventing snap overwrites) while allowing pass-through.
    public func solidCollisionCenters() -> [Point2D] {
        var result: [Point2D] = []
        result.reserveCapacity(cells.count)
        for (coord, kind) in cells {
            if case .ghost(_, solid: false) = kind {
                continue
            }
            result.append(center(for: coord))
        }
        return result
    }

    /// Returns the sorted-first adjacent active Black Hole coordinate, if any.
    public func activeBlackHoleNeighbor(of coord: HexCoord) -> HexCoord? {
        neighbors(of: coord).sorted().first { neighbor in
            if case let .blackHole(active, _) = cells[neighbor], active {
                return true
            }
            return false
        }
    }

    public func bubble(at coord: HexCoord) -> BubbleKind? {
        cells[coord]
    }

    public mutating func set(_ kind: BubbleKind, at coord: HexCoord) {
        precondition(isValidCoord(coord), "Invalid HexCoord \(coord) for parityOffset \(parityOffset)")
        cells[coord] = kind
    }

    @discardableResult
    public mutating func remove(at coord: HexCoord) -> BubbleKind? {
        cells.removeValue(forKey: coord)
    }

    public func ceilingY() -> Double {
        Double(ceilingDropOffset) * Self.rowHeight
    }

    public func center(for coord: HexCoord) -> Point2D {
        let indent = isShortRow(coord.row) ? Self.bubbleRadius : 0.0
        let x = Double(coord.col) * Self.bubbleDiameter + Self.bubbleRadius + indent
        let y = Double(coord.row + ceilingDropOffset) * Self.rowHeight + Self.bubbleRadius
        return Point2D(x: x, y: y)
    }

    public func neighbors(of coord: HexCoord) -> [HexCoord] {
        let short = isShortRow(coord.row)
        let drLeft = short ? 0 : -1
        let drRight = short ? 1 : 0

        let candidates = [
            HexCoord(row: coord.row - 1, col: coord.col + drLeft),
            HexCoord(row: coord.row - 1, col: coord.col + drRight),
            HexCoord(row: coord.row, col: coord.col - 1),
            HexCoord(row: coord.row, col: coord.col + 1),
            HexCoord(row: coord.row + 1, col: coord.col + drLeft),
            HexCoord(row: coord.row + 1, col: coord.col + drRight),
        ]
        return candidates.filter { isValidCoord($0) }
    }

    /// Finds the nearest valid unoccupied cell to `point` within `[minRow, maxRow]`. Never returns an occupied cell.
    public func nearestEmptyCoord(
        to point: Point2D,
        minRow: Int = 0,
        maxRow: Int? = nil
    ) -> HexCoord? {
        let maxGridRow = HexGrid.dangerRow + 17
        let effectiveMinRow = min(maxGridRow, max(0, minRow))
        let effectiveMaxRow = min(
            maxGridRow,
            max(
                effectiveMinRow,
                maxRow ?? maxGridRow
            )
        )
        let approxRow = Int(((point.y - Self.bubbleRadius) / Self.rowHeight).rounded()) - ceilingDropOffset
        let maxSearchRow = max(effectiveMinRow, min(effectiveMaxRow, approxRow + 2))
        let minSearchRow = max(effectiveMinRow, min(maxSearchRow, approxRow - 2))

        // Only prefer a supported cell within local collision proximity so open-corridor
        // visible-top-edge impacts snap at the impact point instead of teleporting sideways.
        let maxLocalSupportDistSq = (Self.bubbleDiameter * 1.25) * (Self.bubbleDiameter * 1.25)
        var bestSupported: (coord: HexCoord, distSq: Double)?
        var bestAny: (coord: HexCoord, distSq: Double)?

        for row in minSearchRow...maxSearchRow {
            let cols = columnCount(forRow: row)
            for col in 0..<cols {
                let coord = HexCoord(row: row, col: col)
                guard cells[coord] == nil else { continue }
                let distSq = center(for: coord).distanceSquared(to: point)

                if bestAny == nil || distSq < bestAny!.distSq {
                    bestAny = (coord, distSq)
                }

                let supported = (row == 0) || neighbors(of: coord).contains(where: { cells[$0] != nil })
                if supported && distSq <= maxLocalSupportDistSq && (bestSupported == nil || distSq < bestSupported!.distSq) {
                    bestSupported = (coord, distSq)
                }
            }
        }
        if let best = bestSupported?.coord ?? bestAny?.coord {
            return best
        }

        // Full-grid fallback so snapping can never overwrite an occupied cell.
        var fallbackSupported: (coord: HexCoord, distSq: Double)?
        var fallbackAny: (coord: HexCoord, distSq: Double)?
        let fallbackMaxRow = min(maxGridRow, max(effectiveMaxRow, maxSearchRow + 4))
        for row in effectiveMinRow...fallbackMaxRow {
            let cols = columnCount(forRow: row)
            for col in 0..<cols {
                let coord = HexCoord(row: row, col: col)
                guard cells[coord] == nil else { continue }
                let distSq = center(for: coord).distanceSquared(to: point)
                if fallbackAny == nil || distSq < fallbackAny!.distSq {
                    fallbackAny = (coord, distSq)
                }
                let supported = (row == 0) || neighbors(of: coord).contains(where: { cells[$0] != nil })
                if supported && (fallbackSupported == nil || distSq < fallbackSupported!.distSq) {
                    fallbackSupported = (coord, distSq)
                }
            }
        }
        return fallbackSupported?.coord ?? fallbackAny?.coord
    }

    public func isRowVisible(_ row: Int, cameraTopRow: Double) -> Bool {
        Double(row + ceilingDropOffset) >= floor(cameraTopRow) - 1e-9
    }

    public func visibleColors(cameraTopRow: Double) -> [BubbleColor] {
        var present = Set<BubbleColor>()
        for (coord, kind) in cells {
            guard isRowVisible(coord.row, cameraTopRow: cameraTopRow) else { continue }
            switch kind {
            case let .color(color):
                present.insert(color)
            case let .chameleon(active, alternate):
                present.insert(active)
                present.insert(alternate)
            case let .ice(color):
                present.insert(color)
            case let .ghost(color, _):
                present.insert(color)
            case let .duo(outer, inner):
                present.insert(outer)
                present.insert(inner)
            case let .paint(color):
                present.insert(color)
            case let .plusMoves(color, _), let .minusMoves(color, _):
                present.insert(color)
            case .stone, .rainbow, .bomb, .lightning, .fireball, .wood, .cloud, .blackHole:
                break
            }
        }
        return BubbleColor.allCases.filter { present.contains($0) }
    }

    public func remainingColors() -> [BubbleColor] {
        var present = Set<BubbleColor>()
        for kind in cells.values {
            switch kind {
            case let .color(color):
                present.insert(color)
            case let .chameleon(active, alternate):
                present.insert(active)
                present.insert(alternate)
            case let .ice(color):
                present.insert(color)
            case let .ghost(color, _):
                present.insert(color)
            case let .duo(outer, inner):
                present.insert(outer)
                present.insert(inner)
            case let .paint(color):
                present.insert(color)
            case let .plusMoves(color, _), let .minusMoves(color, _):
                present.insert(color)
            case .stone, .rainbow, .bomb, .lightning, .fireball, .wood, .cloud, .blackHole:
                break
            }
        }
        return BubbleColor.allCases.filter { present.contains($0) }
    }

    /// Returns all coordinates in a valid match-3+ cluster originating at `start`.
    /// - `.stone`, `.ice`, `.lightning`, `.bomb`, `.fireball` never color-match.
    /// - `.color(c)` and `.chameleon(c, _)` flood through matching colors and `.rainbow`.
    /// - `.rainbow` checks every adjacent matchable color and unions all clusters reaching >= 3.
    public func matchingCluster(from start: HexCoord) -> Set<HexCoord> {
        guard let startKind = cells[start] else { return [] }

        switch startKind {
        case .stone, .bomb, .ice, .lightning, .fireball, .wood, .cloud, .blackHole:
            return []
        case let .ghost(_, solid) where !solid:
            return []
        case let .color(targetColor),
             let .chameleon(targetColor, _),
             let .ghost(targetColor, _),
             let .duo(targetColor, _),
             let .paint(targetColor),
             let .plusMoves(targetColor, _),
             let .minusMoves(targetColor, _):
            let cluster = floodColorCluster(targetColor, startingFrom: start)
            return cluster.count >= 3 ? cluster : []
        case .rainbow:
            var rainbowQueue = [start]
            var visitedRainbows: Set<HexCoord> = [start]
            var adjacentColors = Set<BubbleColor>()

            while !rainbowQueue.isEmpty {
                let current = rainbowQueue.removeFirst()
                for neighbor in neighbors(of: current) {
                    guard let neighborKind = cells[neighbor] else { continue }
                    if neighborKind == .rainbow {
                        if visitedRainbows.insert(neighbor).inserted {
                            rainbowQueue.append(neighbor)
                        }
                    } else if let color = neighborKind.bubbleColor {
                        adjacentColors.insert(color)
                    }
                }
            }

            var matched = Set<HexCoord>()
            for color in BubbleColor.allCases where adjacentColors.contains(color) {
                let cluster = floodColorCluster(color, startingFrom: start)
                if cluster.count >= 3 {
                    matched.formUnion(cluster)
                }
            }
            return matched
        }
    }

    private func floodColorCluster(_ color: BubbleColor, startingFrom start: HexCoord) -> Set<HexCoord> {
        var visited: Set<HexCoord> = [start]
        var queue = [start]

        while !queue.isEmpty {
            let current = queue.removeFirst()
            for neighbor in neighbors(of: current) {
                guard !visited.contains(neighbor), let kind = cells[neighbor] else { continue }
                if kind == .rainbow || kind.bubbleColor == color {
                    visited.insert(neighbor)
                    queue.append(neighbor)
                }
            }
        }
        return visited
    }

    /// Multi-ring hex blast radius around `center` (defaults to 2-ring = up to 19 cells for Bubble Pop parity).
    public func bombBlastCoords(around center: HexCoord, radius: Int = 2) -> Set<HexCoord> {
        let clampedRadius = max(0, radius)
        var visited = Set<HexCoord>()
        var frontier: [(coord: HexCoord, depth: Int)] = [(center, 0)]
        visited.insert(center)

        var head = 0
        while head < frontier.count {
            let item = frontier[head]
            head += 1
            if item.depth >= clampedRadius { continue }
            for neighbor in neighbors(of: item.coord) {
                if visited.insert(neighbor).inserted {
                    frontier.append((neighbor, item.depth + 1))
                }
            }
        }
        return visited.filter { cells[$0] != nil }
    }

    /// Returns all occupied coordinates adjacent to `coords` satisfying `predicate`.
    public func adjacentCoords(around coords: Set<HexCoord>, matching predicate: (BubbleKind) -> Bool) -> [HexCoord] {
        var found = Set<HexCoord>()
        for coord in coords {
            for neighbor in neighbors(of: coord) {
                if let kind = cells[neighbor], predicate(kind) {
                    found.insert(neighbor)
                }
            }
        }
        return found.sorted()
    }

    /// Finds any on-board `.bomb` cells adjacent to `coords`.
    public func adjacentBombCoords(around coords: Set<HexCoord>) -> [HexCoord] {
        adjacentCoords(around: coords) { $0 == .bomb }
    }

    /// Finds any `.cloud` cells adjacent to `coords`.
    public func adjacentCloudCoords(around coords: Set<HexCoord>) -> [HexCoord] {
        adjacentCoords(around: coords) { $0 == .cloud }
    }

    /// Damages every `.wood(hits:)` cell in `targets` by 1 hit, returning `(cracked, destroyed)`.
    public mutating func damageWood(at targets: Set<HexCoord>) -> (cracked: [BubblePlacement], destroyed: [BubblePlacement]) {
        var cracked: [BubblePlacement] = []
        var destroyed: [BubblePlacement] = []
        for coord in targets.sorted() {
            guard case let .wood(hits) = cells[coord] else { continue }
            let pos = center(for: coord)
            if hits > 1 {
                let updated = BubbleKind.wood(hits: hits - 1)
                cells[coord] = updated
                cracked.append(BubblePlacement(coord: coord, kind: updated, position: pos))
            } else {
                cells.removeValue(forKey: coord)
                destroyed.append(BubblePlacement(coord: coord, kind: .wood(hits: 1), position: pos))
            }
        }
        return (cracked, destroyed)
    }

    /// Recolors every regular `.color(_)` neighbor around `source` to `color`.
    public mutating func applyPaintSplash(from source: HexCoord, color: BubbleColor) -> [BubblePlacement] {
        var splashed: [BubblePlacement] = []
        for neighbor in neighbors(of: source).sorted() {
            guard case let .color(existing) = cells[neighbor], existing != color else { continue }
            let updated = BubbleKind.color(color)
            cells[neighbor] = updated
            splashed.append(BubblePlacement(coord: neighbor, kind: updated, position: center(for: neighbor)))
        }
        return splashed
    }

    /// Alternates every `.chameleon(a, b)` to `.chameleon(b, a)`, flips `.ghost(c, solid)` phase,
    /// and toggles switching `.blackHole(active, switches: true)` active/dormant state.
    public mutating func advanceTurnToggles() {
        for (coord, kind) in cells {
            switch kind {
            case let .chameleon(a, b):
                cells[coord] = .chameleon(b, a)
            case let .ghost(c, solid):
                cells[coord] = .ghost(color: c, solid: !solid)
            case let .blackHole(active, switches) where switches:
                cells[coord] = .blackHole(active: !active, switches: true)
            default:
                break
            }
        }
    }

    /// Returns all occupied coordinates in `coord.row` (cleared when a `.lightning` bubble discharges).
    public func lightningRowCoords(for coord: HexCoord) -> Set<HexCoord> {
        var cleared = Set<HexCoord>()
        for key in cells.keys where key.row == coord.row {
            cleared.insert(key)
        }
        return cleared
    }

    /// Selects the struck horizontal row on the **pre-shot** grid for a launched Row Lightning booster.
    /// Prefers the occupied row above `snapCoord` when hitting from below, then `snapCoord.row`, then below;
    /// returns `nil` if no occupied cell is adjacent to `snapCoord` (no self-pop).
    public func lightningTargetRow(forSnap snapCoord: HexCoord) -> Int? {
        let occupiedNeighbors = neighbors(of: snapCoord).filter { cells[$0] != nil }
        if snapCoord.row > 0, occupiedNeighbors.contains(where: { $0.row == snapCoord.row - 1 }) {
            return snapCoord.row - 1
        }
        if occupiedNeighbors.contains(where: { $0.row == snapCoord.row }) || cells.keys.contains(where: { $0.row == snapCoord.row }) {
            return snapCoord.row
        }
        if occupiedNeighbors.contains(where: { $0.row == snapCoord.row + 1 }) {
            return snapCoord.row + 1
        }
        return nil
    }

    /// Finds any `.lightning` cells adjacent to `coords`.
    public func adjacentLightningCoords(around coords: Set<HexCoord>) -> [HexCoord] {
        var found = Set<HexCoord>()
        for coord in coords {
            for neighbor in neighbors(of: coord) where cells[neighbor] == .lightning {
                found.insert(neighbor)
            }
        }
        return found.sorted()
    }

    /// Cracks every `.ice(color)` cell adjacent to `coords` into `.color(color)` and returns sorted cracked coords.
    @discardableResult
    public mutating func crackAdjacentIce(around coords: Set<HexCoord>) -> [HexCoord] {
        var toCrack = Set<HexCoord>()
        for coord in coords {
            for neighbor in neighbors(of: coord) {
                if case .ice = cells[neighbor] {
                    toCrack.insert(neighbor)
                }
            }
        }
        let sorted = toCrack.sorted()
        for coord in sorted {
            if case let .ice(color) = cells[coord] {
                cells[coord] = .color(color)
            }
        }
        return sorted
    }

    /// Alternates every `.chameleon(a, b)` on the board to `.chameleon(b, a)`.
    public mutating func cycleChameleons() {
        for (coord, kind) in cells {
            if case let .chameleon(a, b) = kind {
                cells[coord] = .chameleon(b, a)
            }
        }
    }

    /// Returns all occupied coordinates not connected to logical row `0` (the ceiling) OR a `.cloud` anchor.
    public func floatingCoords() -> Set<HexCoord> {
        var anchored = Set<HexCoord>()
        var queue: [HexCoord] = []

        for (coord, kind) in cells where coord.row == 0 || kind == .cloud {
            anchored.insert(coord)
            queue.append(coord)
        }

        var head = 0
        while head < queue.count {
            let current = queue[head]
            head += 1
            for neighbor in neighbors(of: current) where cells[neighbor] != nil {
                if anchored.insert(neighbor).inserted {
                    queue.append(neighbor)
                }
            }
        }

        var floating = Set<HexCoord>()
        for coord in cells.keys where !anchored.contains(coord) {
            floating.insert(coord)
        }
        return floating
    }

    public func lowestVisualRow() -> Int? {
        let safeOffset = SaveBounds.clamp(ceilingDropOffset, min: 0, max: SaveBounds.maxCeilingDropOffset)
        return cells.keys.map { SaveBounds.clamp($0.row, min: 0, max: SaveBounds.maxGridRow) + safeOffset }.max()
    }

    public func isInDangerZone(dangerRow: Int = HexGrid.dangerRow, cameraTopRow: Double = 0.0) -> Bool {
        guard let lowest = lowestVisualRow() else { return false }
        return Double(lowest) - cameraTopRow >= Double(dangerRow - 2)
    }

    public func hasReachedDangerLine(dangerRow: Int = HexGrid.dangerRow, cameraTopRow: Double = 0.0) -> Bool {
        let safeOffset = SaveBounds.clamp(ceilingDropOffset, min: 0, max: SaveBounds.maxCeilingDropOffset)
        let threshold = Double(dangerRow) + cameraTopRow
        return cells.keys.contains(where: { Double(SaveBounds.clamp($0.row, min: 0, max: SaveBounds.maxGridRow) + safeOffset) >= threshold - 1e-9 })
    }

    /// Inserts a new top row for Endless mode, flipping parity and shifting existing bubbles straight down.
    public mutating func pushTopRow(_ rowBubbles: [BubbleKind]) {
        parityOffset ^= 1
        var shifted: [HexCoord: BubbleKind] = [:]
        shifted.reserveCapacity(cells.count + rowBubbles.count)

        for (coord, kind) in cells {
            shifted[HexCoord(row: coord.row + 1, col: coord.col)] = kind
        }

        let maxCols = columnCount(forRow: 0)
        for col in 0..<min(maxCols, rowBubbles.count) {
            shifted[HexCoord(row: 0, col: col)] = rowBubbles[col]
        }
        cells = shifted
    }
}
