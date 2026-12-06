import XCTest
@testable import WhiskersCore

final class DeterministicRNGTests: XCTestCase {
    func testSameSeedProducesIdenticalSequence() {
        var a = DeterministicRNG(seed: 0x1234_5678_9ABC_DEF0)
        var b = DeterministicRNG(seed: 0x1234_5678_9ABC_DEF0)

        let seqA = (0..<64).map { _ in a.nextUInt64() }
        let seqB = (0..<64).map { _ in b.nextUInt64() }
        XCTAssertEqual(seqA, seqB)
    }

    func testDifferentSeedsDiverge() {
        var a = DeterministicRNG(seed: 1)
        var b = DeterministicRNG(seed: 2)

        let seqA = (0..<16).map { _ in a.nextUInt64() }
        let seqB = (0..<16).map { _ in b.nextUInt64() }
        XCTAssertNotEqual(seqA, seqB)
    }

    func testZeroSeedIsNonDegenerate() {
        var rng = DeterministicRNG(seed: 0)
        let values = (0..<32).map { _ in rng.nextUInt64() }
        XCTAssertTrue(values.contains(where: { $0 != 0 }))
    }

    func testNextIntStaysWithinBoundsAndCoversValues() {
        var rng = DeterministicRNG(seed: 42)
        var seen = Set<Int>()
        for _ in 0..<500 {
            let value = rng.nextInt(upperBound: 6)
            XCTAssertGreaterThanOrEqual(value, 0)
            XCTAssertLessThan(value, 6)
            seen.insert(value)
        }
        XCTAssertEqual(seen, Set(0..<6))
    }
}
