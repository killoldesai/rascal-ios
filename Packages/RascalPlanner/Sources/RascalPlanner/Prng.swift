import Foundation

/// SplitMix64. Mirrors `rascal_data/prng.py` exactly, so the app and the server pick the same weeks.
public struct Prng {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func nextU64() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1), 53 bits.
    public mutating func random() -> Double {
        Double(nextU64() >> 11) * (1.0 / 9007199254740992.0)
    }
}

/// Python's `round(x, digits)`: correctly rounded decimal, ties to even.
func pyRound(_ x: Double, _ digits: Int) -> Double {
    Double(String(format: "%.\(digits)f", x)) ?? x
}
