/// Deterministic pseudo-random generator (SplitMix64 seeding + Xoshiro256++),
/// keeping replays, level generation, and regression tests reproducible.
public struct DeterministicRNG: Sendable, Equatable, Codable {
    private var s0: UInt64
    private var s1: UInt64
    private var s2: UInt64
    private var s3: UInt64

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let s0 = try c.decode(UInt64.self, forKey: .s0)
        let s1 = try c.decode(UInt64.self, forKey: .s1)
        let s2 = try c.decode(UInt64.self, forKey: .s2)
        let s3 = try c.decode(UInt64.self, forKey: .s3)
        guard (s0 | s1 | s2 | s3) != 0 else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "All-zero DeterministicRNG state is invalid")
            )
        }
        self.s0 = s0
        self.s1 = s1
        self.s2 = s2
        self.s3 = s3
    }

    public init(seed: UInt64) {
        var z = seed
        func splitMix64() -> UInt64 {
            z &+= 0x9E37_79B9_7F4A_7C15
            var r = z
            r = (r ^ (r >> 30)) &* 0xBF58_476D_1CE4_E5B9
            r = (r ^ (r >> 27)) &* 0x94D0_49BB_1331_11EB
            return r ^ (r >> 31)
        }
        self.s0 = splitMix64()
        self.s1 = splitMix64()
        self.s2 = splitMix64()
        self.s3 = splitMix64()
        if (s0 | s1 | s2 | s3) == 0 {
            self.s0 = 1
        }
    }

    public mutating func nextUInt64() -> UInt64 {
        let result = rotl(s0 &+ s3, 23) &+ s0
        let t = s1 << 17
        s2 ^= s0
        s3 ^= s1
        s1 ^= s2
        s0 ^= s3
        s2 ^= t
        s3 = rotl(s3, 45)
        return result
    }

    /// Uniform value in `[0, upperBound)`.
    public mutating func nextInt(upperBound: Int) -> Int {
        precondition(upperBound > 0, "upperBound must be positive")
        let bound = UInt64(upperBound)
        let threshold = (0 &- bound) % bound
        while true {
            let value = nextUInt64()
            if value >= threshold {
                return Int(value % bound)
            }
        }
    }

    private func rotl(_ x: UInt64, _ k: Int) -> UInt64 {
        (x << k) | (x >> (64 - k))
    }
}
