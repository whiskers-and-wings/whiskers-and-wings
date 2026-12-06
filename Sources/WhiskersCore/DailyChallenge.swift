import Foundation

/// Offline deterministic Daily Seeded Challenge derived strictly from local calendar date (`YYYY-MM-DD`).
public enum DailyChallenge {
    public static func todayDateKey(now: Date = Date(), timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public static func previousDateKey(before dateKey: String) -> String? {
        let parts = dateKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        guard let date = cal.date(from: comps),
              let prev = cal.date(byAdding: .day, value: -1, to: date)
        else {
            return nil
        }
        let pc = cal.dateComponents([.year, .month, .day], from: prev)
        guard let y = pc.year, let m = pc.month, let d = pc.day else { return nil }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Stable FNV-1a 64-bit hash of `"whiskers.daily." + dateKey`.
    public static func seed(forDateKey dateKey: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in ("whiskers.daily." + dateKey).utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01B3
        }
        return hash == 0 ? 1 : hash
    }

    /// Generates a deterministic, symmetrical, 100% ceiling-anchored 11-row stage for `dateKey`.
    public static func stage(forDateKey dateKey: String) -> StageDefinition {
        let stageSeed = seed(forDateKey: dateKey)
        var rng = DeterministicRNG(seed: stageSeed)

        let worldIndex = rng.nextInt(upperBound: WorldTheme.allCases.count)
        let world = WorldTheme(rawValue: worldIndex) ?? .redPandaGrove
        let palette: [BubbleColor] = [.red, .blue, .green, .yellow, .purple]
        let rowCount = 11 // rows 0...10 -> 12 open rows below above dangerRow = 23

        var grid = HexGrid(parityOffset: 0)
        // Symmetrical sculpted silhouette: wider near top, tapered at bottom, guaranteed row-0 anchor.
        for row in 0..<rowCount {
            let cols = grid.columnCount(forRow: row)
            let trim = max(0, (row - 5) / 2)
            let leftCol = trim
            let rightCol = cols - 1 - trim
            var rowColors: [BubbleColor] = Array(repeating: .red, count: cols)

            for col in leftCol...((leftCol + rightCol) / 2) {
                let mirrored = rightCol - (col - leftCol)
                let chosen: BubbleColor
                if col > leftCol && rng.nextInt(upperBound: 100) < 42 {
                    chosen = rowColors[col - 1]
                } else {
                    chosen = palette[rng.nextInt(upperBound: palette.count)]
                }
                rowColors[col] = chosen
                rowColors[mirrored] = chosen
            }

            for col in leftCol...rightCol {
                let kind: BubbleKind
                if row == 4 && (col == 2 || col == cols - 3) {
                    kind = .stone
                } else if row == 5 && col == cols / 2 {
                    kind = .lightning
                } else if row == 7 && (col == leftCol + 1 || col == rightCol - 1) {
                    kind = .ice(rowColors[col])
                } else {
                    kind = .color(rowColors[col])
                }
                grid.set(kind, at: HexCoord(row: row, col: col))
            }
        }

        // Prune any accidental floating bubbles (should be empty, defensive invariant).
        for floating in grid.floatingCoords() {
            grid.remove(at: floating)
        }

        return StageDefinition(
            id: 0,
            world: world,
            stageInWorld: 0,
            name: "Daily · \(dateKey)",
            shotsPerCeilingDrop: 8,
            allowSpecials: true,
            specialProbability: 0.10,
            parShots: 24,
            initialParity: 0,
            layout: grid.cells,
            palette: palette
        )
    }
}
