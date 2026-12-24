// SPDX-License-Identifier: GPL-2.0-or-later
// The mins and maxs that id's code passes around side by side.

/// A box whose sides lie along the axes, by its smallest and its largest corner (`mins` and `maxs`).
///
/// The box of something that moves is given around the thing's own origin.
///
/// ```swift
/// let player = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
/// let place = player.offset(by: origin)
/// ```
public struct BoundingBox: Sendable, Hashable, Codable {
    /// The corner with the smallest coordinates.
    public var minimum: SIMD3<Float>

    /// The corner with the largest coordinates.
    public var maximum: SIMD3<Float>

    /// A box without a size, at the origin.
    public static let point = BoundingBox(from: .zero, to: .zero)

    /// Creates a box from its corners.
    ///
    /// - Parameters:
    ///   - minimum: The corner with the smallest coordinates.
    ///   - maximum: The corner with the largest coordinates.
    public init(from minimum: SIMD3<Float>, to maximum: SIMD3<Float>) {
        self.minimum = minimum
        self.maximum = maximum
    }

    /// Returns the box moved to another place.
    ///
    /// - Parameter offset: How far to move it.
    /// - Returns: The moved box.
    public func offset(by offset: SIMD3<Float>) -> BoundingBox {
        BoundingBox(from: offset + minimum, to: offset + maximum)
    }
}
