// SPDX-License-Identifier: GPL-2.0-or-later
// challenge_t of id's server/server.h, and SVC_GetChallenge of sv_main.c.
import Quake2Foundation
import Quake2Networking

/// The numbers that were sent to those who want to join.
///
/// Only who gets packets at an address can know its number, so nobody can join in another's name.
///
/// ```swift
/// let number = challenges.number(for: sender, at: clock, random: &random)
/// ```
struct ChallengeList: Sendable {
    /// A number that was sent.
    private struct Challenge: Sendable {
        /// Where it was sent.
        var address = NetAddress.loopback

        /// The number.
        var number: Int32 = 0

        /// When it was made, in milliseconds.
        var time: Int32 = 0
    }

    /// The numbers. id's server starts with zeros, which are for this Mac itself (`MAX_CHALLENGES`).
    private var challenges = [Challenge](repeating: Challenge(), count: 1024)

    /// Returns the number that was sent to an address, or `nil`.
    ///
    /// - Parameter address: The address, whose port doesn't count.
    /// - Returns: The number.
    func number(sentTo address: NetAddress) -> Int32? {
        challenges.first { $0.address.host == address.host }?.number
    }

    /// Returns the number for an address, and makes one if there is none.
    ///
    /// The oldest makes room for it.
    ///
    /// - Parameters:
    ///   - address: The address.
    ///   - time: The host's clock.
    ///   - random: The server's random numbers.
    /// - Returns: The number.
    mutating func number(for address: NetAddress, at time: Int32, random: inout GameRandom) -> Int32 {
        if let number = number(sentTo: address) { return number }
        var oldest = 0
        for index in challenges.indices where challenges[index].time < challenges[oldest].time { oldest = index }
        challenges[oldest] = Challenge(address: address, number: random.next(), time: time)
        return challenges[oldest].number
    }
}
