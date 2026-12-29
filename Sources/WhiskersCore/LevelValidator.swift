import Foundation

public struct LevelValidationIssue: Equatable, Sendable {
    public let stageId: Int
    public let message: String

    public init(stageId: Int, message: String) {
        self.stageId = stageId
        self.message = message
    }
}

/// Pure deterministic structural validator shared by curated packs and `InfiniteLevelGenerator`.
public enum LevelValidator {
    public static func validate(_ stage: StageDefinition) -> [LevelValidationIssue] {
        var issues: [LevelValidationIssue] = []
        if stage.layout.isEmpty {
            issues.append(LevelValidationIssue(stageId: stage.id, message: "Layout must not be empty"))
            return issues
        }
        if stage.shotBudget <= 0 {
            issues.append(LevelValidationIssue(stageId: stage.id, message: "shotBudget must be positive"))
        }
        if stage.starThresholds.count != 3 || !(stage.starThresholds[0] < stage.starThresholds[1] && stage.starThresholds[1] < stage.starThresholds[2]) {
            issues.append(LevelValidationIssue(stageId: stage.id, message: "starThresholds must contain 3 strictly ascending values"))
        }

        var grid = HexGrid(parityOffset: stage.initialParity)
        for (coord, kind) in stage.layout {
            if !grid.isValidCoord(coord) {
                issues.append(LevelValidationIssue(stageId: stage.id, message: "Invalid HexCoord \(coord)"))
                continue
            }
            if coord.row > 23 {
                issues.append(LevelValidationIssue(stageId: stage.id, message: "Row \(coord.row) exceeds 24-row tall limit"))
            }
            grid.set(kind, at: coord)
        }

        let floating = grid.floatingCoords()
        if !floating.isEmpty {
            issues.append(LevelValidationIssue(stageId: stage.id, message: "Unanchored floating bubbles: \(floating.count)"))
        }
        if grid.remainingColors().isEmpty {
            issues.append(LevelValidationIssue(stageId: stage.id, message: "Stage must contain at least one matchable color"))
        }

        switch stage.objective {
        case .clearAll, .shotLimit:
            let unbreakableTop = stage.layout.filter {
                guard $0.key.row == 0 else { return false }
                switch $0.value {
                case .stone, .blackHole: return true
                default: return false
                }
            }
            if !unbreakableTop.isEmpty {
                issues.append(LevelValidationIssue(stageId: stage.id, message: "Unbreakable row-0 blocker on Clear-All/Zen stage"))
            }
        case let .rescueLanterns(coords):
            if coords.isEmpty {
                issues.append(LevelValidationIssue(stageId: stage.id, message: "Rescue objective must have >= 1 lantern"))
            }
            for c in coords {
                guard let kind = stage.layout[c] else {
                    issues.append(LevelValidationIssue(stageId: stage.id, message: "Lantern target \(c) missing from layout"))
                    continue
                }
                switch kind {
                case .stone, .blackHole:
                    issues.append(LevelValidationIssue(stageId: stage.id, message: "Lantern target \(c) cannot be unbreakable blocker"))
                default:
                    break
                }
            }
        case .clearTopRow:
            let topRow = stage.layout.keys.filter { $0.row == 0 }
            if topRow.isEmpty {
                issues.append(LevelValidationIssue(stageId: stage.id, message: "Clear-Top-Row objective requires row-0 cells"))
            }
        }

        return issues
    }
}
