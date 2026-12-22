// SPDX-License-Identifier: GPL-2.0-or-later
// The start of Qcommon_Frame in id's qcommon/common.c.

/// Turns the time that has passed into the length of a frame.
///
/// Two cheats of id's change it: `timescale` slows the game down or speeds it up, and `fixedtime` gives every frame
/// the same length.
///
/// ```swift
/// let clock = HostClock(timeScale: 0.5, fixedTime: 0)
/// clock.frameLength(after: 16)  // 8
/// ```
public struct HostClock: Sendable, Hashable {
    /// The value of `timescale`.
    ///
    /// With 0 the time stays as it is.
    public var timeScale: Float

    /// The value of `fixedtime` in milliseconds, or 0 to measure the time.
    public var fixedTime: Float

    /// Creates a clock.
    ///
    /// - Parameters:
    ///   - timeScale: The value of `timescale`.
    ///   - fixedTime: The value of `fixedtime`.
    public init(timeScale: Float = 1, fixedTime: Float = 0) {
        self.timeScale = timeScale
        self.fixedTime = fixedTime
    }

    /// Returns the length of a frame.
    ///
    /// - Parameter milliseconds: The time since the frame before.
    /// - Returns: The length in milliseconds. It is at least 1 when `timescale` is used.
    public func frameLength(after milliseconds: Int32) -> Int32 {
        if fixedTime != 0 { return Int32(truncatingLikeX86: Double(fixedTime)) }
        if timeScale != 0 { return max(1, Int32(truncatingLikeX86: Double(Float(milliseconds) * timeScale))) }
        return milliseconds
    }
}
