// SPDX-License-Identifier: GPL-2.0-or-later

/// The random numbers of the retail game: the `rand` of Microsoft's C library.
///
/// id's code never seeds it, so every start of the game gives the same numbers. The game, the client and the server
/// each hold a stream of their own, since they run at the same time (design doc, Q-4). The count of calls lets a
/// test see where the port first asks for a number that id's code didn't.
///
/// ```swift
/// var random = GameRandom()
/// let damage = 5 + random.next() % 10
/// ```
public struct GameRandom: Sendable, Hashable, Codable {
    /// The largest number that ``next()`` returns (`RAND_MAX`).
    public static let maximum: Int32 = 0x7FFF

    /// The number that the next one is made from.
    ///
    /// Microsoft's library starts at 1.
    private var state: UInt32 = 1

    /// How many numbers have been taken.
    public private(set) var callCount = 0

    /// Creates a stream at the start of the sequence.
    public init() {}

    /// Returns the next number (`rand`).
    ///
    /// - Returns: A whole number from 0 to 32,767.
    public mutating func next() -> Int32 {
        // The library's own arithmetic, which wraps around in 32 bits.
        state = state &* 214_013 &+ 2_531_011
        callCount += 1
        return Int32(state >> 16) & Self.maximum
    }

    /// Returns the next number as a fraction (`random()` of `g_local.h`).
    ///
    /// - Returns: A number from 0 to 1, both included.
    public mutating func unitValue() -> Float {
        Float(next()) / Float(Self.maximum)
    }

    /// Returns the next number as a fraction with a sign (`crandom()` of `g_local.h`).
    ///
    /// - Returns: A number from -1 to 1, in the double precision that C gives it.
    public mutating func signedValue() -> Double {
        2 * (Double(unitValue()) - 0.5)
    }
}
