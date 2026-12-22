// SPDX-License-Identifier: GPL-2.0-or-later

/// A random number generator that gives the same numbers for the same seed, on every run and every Mac.
///
/// Tests never use the system's generator: a failure on random input has to be repeatable. The algorithm is
/// SplitMix64, whose output is published, so the reference's capture programs can use it too. It is not the
/// game's own `rand`, which `Quake2Foundation` provides.
///
/// ```swift
/// var generator = SeededGenerator(seed: 42)
/// let start = Float.random(in: -512...512, using: &generator)
/// ```
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    /// The counter that the next number is made from.
    private var state: UInt64

    /// Creates a generator.
    ///
    /// - Parameter seed: Any number; equal seeds give equal sequences.
    public init(seed: UInt64) {
        state = seed
    }

    /// Returns the next 64 random bits and moves on.
    ///
    /// - Returns: A number spread evenly over all 64-bit values.
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
