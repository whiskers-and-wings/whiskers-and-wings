import Foundation

/// Tall 11-column alternating hex grid (`11` bubbles on unshifted rows, `10` on shifted rows)
/// with 23 playable rows down before the danger line (10–12 starting rows + 11–13 empty rows below).
public struct HexGrid: Equatable, Sendable {
    public static let evenRowColumns = 11
    public static let oddRowColumns = 10
    public static let bubbleRadius: Double = 1.0
    public static let bubbleDiameter: Double = 2.0
    public static let rowHeight: Double = 3.0.squareRoot() * bubbleRadius
    public static let boardWidth: Double = Double(evenRowColumns) * bubbleDiameter
    public static let dangerRow: Int = 23
    public static let dangerLineY: Double = Double(dangerRow) * rowHeight
    public static let launcherOrigin = Point2D(x: boardWidth * 0.5, y: dangerLineY + 2.7)
    public static let boardHeight: Double = dangerLineY + 4.7

    /// Row `r` is short (7 cols, shifted +radius) iff `(r + parityOffset) % 2 == 1`.
    public var parityOffset: Int
    /// Visual row offset lowered by Puzzle mode's descending solid ceiling.
    public var ceilingDropOffset: Int
    public private(set) var cells: [HexCoord: BubbleKind]

    public init(parityOffset: Int = 0, ceilingDropOffset: Int = 0, cells: [HexCoord: BubbleKind] = [:]) {
        self.parityOffset = parityOffset & 1
        self.ceilingDropOffset = max(0, ceilingDropOffset)
        self.cells = cells
    }

    public func isShortRow(_ row: Int) -> Bool {
        ((row + parityOffset) & 1) == 1
    }

    public func columnCount(forRow row: Int) -> Int {
        isShortRow(row) ? Self.oddRowColumns : Self.evenRowColumns
    }

    public func isValidCoord(_ coord: HexCoord) -> Bool {
        coord.row >= 0 && coord.col >= 0 && coord.col < columnCount(forRow: coord.row)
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

    /// Finds the nearest valid unoccupied cell to `point`. When `requireSupport` is true,
    /// prefers cells anchored to row 0 or adjacent to an occupied bubble so snapped shots
    /// never detach into empty space.
    public func nearestEmptyCoord(to point: Point2D, maxRow: Int = HexGrid.dangerRow + 3) -> HexCoord? {
        let approxRow = Int(((point.y - Self.bubbleRadius) / Self.rowHeight).rounded()) - ceilingDropOffset
        let minSearchRow = max(0, approxRow - 2)
        let maxSearchRow = max(minSearchRow, min(maxRow, approxRow + 2))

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
                if supported && (bestSupported == nil || distSq < bestSupported!.distSq) {
                    bestSupported = (coord, distSq)
                }
            }
        }
        if let best = bestSupported?.coord ?? bestAny?.coord {
            return best
        }

        // Full-grid fallback so snapping can never overwrite an occupied cell.
        var fallback: (coord: HexCoord, distSq: Double)?
        for row in 0...max(maxRow, maxSearchRow + 4) {
            let cols = columnCount(forRow: row)
            for col in 0..<cols {
                let coord = HexCoord(row: row, col: col)
                guard cells[coord] == nil else { continue }
                let distSq = center(for: coord).distanceSquared(to: point)
                if fallback == nil || distSq < fallback!.distSq {
                    fallback = (coord, distSq)
                }
            }
            if let found = fallback {
                return found.coord
            }
        }
        return nil
    }

    public func remainingColors() -> [BubbleColor] {
        var present = Set<BubbleColor>()
        for kind in cells.values {
            if case let .color(color) = kind {
                present.insert(color)
            }
        }
        return BubbleColor.allCases.filter { present.contains($0) }
    }

    /// Returns all coordinates in a valid match-3+ cluster originating at `start`.
    /// - `.stone` never matches.
    /// - `.color(c)` floods through `.color(c)` and `.rainbow` wildcards.
    /// - `.rainbow` checks every adjacent color and unions all clusters reaching >= 3.
    public func matchingCluster(from start: HexCoord) -> Set<HexCoord> {
        guard let startKind = cells[start] else { return [] }

        switch startKind {
        case .stone, .bomb:
            return []
        case let .color(targetColor):
            let cluster = floodColorCluster(targetColor, startingFrom: start)
            return cluster.count >= 3 ? cluster : []
        case .rainbow:
            // Collect all adjacent colors reachable through connected rainbows.
            var rainbowQueue = [start]
            var visitedRainbows: Set<HexCoord> = [start]
            var adjacentColors = Set<BubbleColor>()

            while !rainbowQueue.isEmpty {
                let current = rainbowQueue.removeFirst()
                for neighbor in neighbors(of: current) {
                    guard let neighborKind = cells[neighbor] else { continue }
                    switch neighborKind {
                    case .rainbow:
                        if visitedRainbows.insert(neighbor).inserted {
                            rainbowQueue.append(neighbor)
                        }
                    case let .color(color):
                        adjacentColors.insert(color)
                    case .stone, .bomb:
                        break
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
                switch kind {
                case .color(color), .rainbow:
                    visited.insert(neighbor)
                    queue.append(neighbor)
                default:
                    break
                }
            }
        }
        return visited
    }

    /// 1-ring blast radius around `center` (including `center` and any `.stone` neighbors).
    public func bombBlastCoords(around center: HexCoord) -> Set<HexCoord> {
        var blasted = Set<HexCoord>()
        if cells[center] != nil {
            blasted.insert(center)
        }
        for neighbor in neighbors(of: center) where cells[neighbor] != nil {
            blasted.insert(neighbor)
        }
        return blasted
    }

    /// Returns all occupied coordinates not connected to logical row `0` (the ceiling).
    public func floatingCoords() -> Set<HexCoord> {
        var anchored = Set<HexCoord>()
        var queue: [HexCoord] = []

        for coord in cells.keys where coord.row == 0 {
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

    public func hasReachedDangerLine(dangerRow: Int = HexGrid.dangerRow) -> Bool {
        cells.keys.contains(where: { $0.row + ceilingDropOffset >= dangerRow })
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
