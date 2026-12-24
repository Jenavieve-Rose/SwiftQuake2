// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from monster_flash_offset of id's game/m_flash.c. Don't change it by hand.

extension MonsterFlash {
    /// Where the muzzle is on the monster (`monster_flash_offset`): ahead, to the right and up, in units.
    ///
    /// ```swift
    /// let muzzle = MonsterWeapon.tankBlaster.flashes[0].offset  // 20.7, -18.5, 28.7
    /// ```
    public var offset: SIMD3<Float> {
        Self.offsets[Int(rawValue)]
    }

    /// Returns a place whose distances id gave as products, which C computes in double and then rounds.
    ///
    /// - Parameters:
    ///   - size: How much larger the model is than its tables say.
    ///   - front: How far in front, before the size.
    ///   - right: How far to the right, before the size.
    ///   - height: How far above, before the size.
    /// - Returns: The place.
    private static func times(_ size: Double, _ front: Double, _ right: Double, _ height: Double) -> SIMD3<Float> {
        SIMD3<Float>(SIMD3(front * size, right * size, height * size))
    }

    /// The places of all muzzles, in the order of their numbers.
    private static let offsets: [SIMD3<Float>] = [
        SIMD3(0, 0, 0), SIMD3(20.7, -18.5, 28.7), SIMD3(16.6, -21.5, 30.1), SIMD3(11.8, -23.9, 32.1),
        SIMD3(22.9, -0.7, 25.3), SIMD3(22.2, 6.2, 22.3), SIMD3(19.4, 13.1, 18.6), SIMD3(19.4, 18.8, 18.6),
        SIMD3(17.9, 25, 18.6), SIMD3(14.1, 30.5, 20.6), SIMD3(9.3, 35.3, 22.1), SIMD3(4.7, 38.4, 22.1),
        SIMD3(-1.1, 40.4, 24.1), SIMD3(-6.5, 41.2, 24.1), SIMD3(3.2, 40.1, 24.7), SIMD3(11.7, 36.7, 26),
        SIMD3(18.9, 31.3, 26), SIMD3(24.4, 24.4, 26.4), SIMD3(27.1, 17.1, 27.2), SIMD3(28.5, 9.1, 28),
        SIMD3(27.1, 2.2, 28), SIMD3(24.9, -2.8, 28), SIMD3(21.6, -7, 26.4), SIMD3(6.2, 29.1, 49.1),
        SIMD3(6.9, 23.8, 49.1), SIMD3(8.3, 17.8, 49.5), SIMD3(26.6, 7.1, 13.1), SIMD3(18.2, 7.5, 15.4),
        SIMD3(17.2, 10.3, 17.9), SIMD3(17, 12.8, 20.1), SIMD3(15.1, 14.1, 21.8), SIMD3(11.8, 17.2, 23.1),
        SIMD3(11.4, 20.2, 21), SIMD3(9, 23, 18.9), SIMD3(13.9, 18.6, 17.7), SIMD3(15.4, 15.6, 15.8),
        SIMD3(10.2, 15.2, 25.1), SIMD3(-1.9, 15.1, 28.2), SIMD3(-12.4, 13, 20.2), times(1.2, 10.6, 7.7, 7.8),
        times(1.2, 21.1, 3.6, 19.0), times(1.2, 10.6, 7.7, 7.8), times(1.2, 21.1, 3.6, 19.0),
        times(1.2, 10.6, 7.7, 7.8), times(1.2, 21.1, 3.6, 19.0), times(1.15, 30.1, 3.9, 19.6),
        times(1.15, 29.1, 2.5, 20.7), times(1.15, 28.2, 2.5, 22.2), times(1.15, 28.2, 3.6, 22.0),
        times(1.15, 26.9, 2.0, 23.4), times(1.15, 26.5, 0.6, 20.8), times(1.15, 26.9, 0.5, 21.5),
        times(1.15, 29.0, 2.4, 19.5), times(1.15, 4.6, -16.8, 7.3), times(1.15, 4.6, -16.8, 7.3),
        times(1.15, 4.6, -16.8, 7.3), times(1.15, 4.6, -16.8, 7.3), SIMD3(24.8, -9, 39), SIMD3(12.1, 13.4, -14.5),
        SIMD3(12.1, -7.4, -14.5), SIMD3(12.1, 5.4, 16.5), SIMD3(30, 18, 28), SIMD3(32.5, -0.8, 10),
        SIMD3(18.4, 7.4, 9.6), SIMD3(30, 30, 88.5), SIMD3(30, 30, 88.5), SIMD3(30, 30, 88.5), SIMD3(30, 30, 88.5),
        SIMD3(30, 30, 88.5), SIMD3(30, 30, 88.5), SIMD3(16, -22.5, 91.2), SIMD3(16, -33.4, 86.7),
        SIMD3(16, -42.8, 83.3), SIMD3(32, -40, 70), SIMD3(32, -40, 70), SIMD3(32, -40, 70), SIMD3(32, -40, 70),
        SIMD3(32, -40, 70), SIMD3(22, 16, 10), SIMD3(22, 8, 10), SIMD3(22, -8, 10), SIMD3(22, -16, 10),
        SIMD3(32.5, -0.8, 10), times(1.2, 20.8, 10.1, -2.7), times(1.2, 20.8, 10.1, -2.7), times(1.2, 20.8, 10.1, -2.7),
        times(1.2, 7.6, 9.3, 0.8), times(1.2, 7.6, 9.3, 0.8), times(1.2, 7.6, 9.3, 0.8), times(1.2, 30.5, 9.9, -18.7),
        times(1.2, 30.5, 9.9, -18.7), times(1.2, 30.5, 9.9, -18.7), times(1.2, 27.6, 3.4, -10.4),
        times(1.2, 27.6, 3.4, -10.4), times(1.2, 27.6, 3.4, -10.4), times(1.2, 28.9, 4.6, -8.1),
        times(1.2, 28.9, 4.6, -8.1), times(1.2, 28.9, 4.6, -8.1), times(1.2, 31.5, 9.6, 10.1),
        times(1.2, 34.5, 9.6, 6.1), times(1.2, 34.5, 9.6, 6.1), SIMD3(17, -19.5, 62.9), SIMD3(-3.6, -24.1, 59.5),
        SIMD3(-1.6, -19.3, 59.5), SIMD3(-0.1, -14.4, 59.5), SIMD3(2, -7.6, 59.5), SIMD3(3.4, 1.3, 59.5),
        SIMD3(3.7, 11.1, 59.5), SIMD3(-0.3, 22.3, 59.5), SIMD3(-6, 33, 59.5), SIMD3(-9.3, 36.4, 59.5),
        SIMD3(-7, 35, 59.5), SIMD3(-2.1, 29, 59.5), SIMD3(3.9, 17.3, 59.5), SIMD3(6.1, 5.8, 59.5),
        SIMD3(5.9, -4.4, 59.5), SIMD3(4.2, -14.1, 59.5), SIMD3(2.4, -18.8, 59.5), SIMD3(-1.8, -25.5, 59.5),
        SIMD3(-17.3, 7.8, 72.4), SIMD3(78.5, -47.1, 96), SIMD3(78.5, -47.1, 96), SIMD3(78.5, -47.1, 96),
        SIMD3(78.5, -47.1, 96), SIMD3(78.5, -47.1, 96), SIMD3(78.5, -47.1, 96), SIMD3(78.5, 46.7, 96),
        SIMD3(78.5, 46.7, 96), SIMD3(78.5, 46.7, 96), SIMD3(78.5, 46.7, 96), SIMD3(78.5, 46.7, 96),
        SIMD3(78.5, 46.7, 96), SIMD3(6.3, -9, 111.2), SIMD3(32, 40, 70), SIMD3(32, 40, 70), SIMD3(32, 40, 70),
        SIMD3(32, 40, 70), SIMD3(32, 40, 70), SIMD3(56, -32, 32), SIMD3(56, 32, 32), SIMD3(42, 24, 50), SIMD3(16, 0, 0),
        SIMD3(16, 0, 0), SIMD3(16, 0, 0), SIMD3(24, 0, 6), SIMD3(32.5, -0.8, 10), SIMD3(12.1, 5.4, 16.5),
        SIMD3(32, 0, 6), SIMD3(57.72, 14.5, 88.81), SIMD3(56, 32, 32), SIMD3(62, -20, 84), SIMD3(32, 0, 6),
        SIMD3(61, -32, 12), SIMD3(61, 32, 12), SIMD3(17, -62, 91), SIMD3(68, 12, 86), SIMD3(47.5, 56, 89),
        SIMD3(54, 52, 91), SIMD3(58, 40, 91), SIMD3(68, 30, 88), SIMD3(74, 20, 88), SIMD3(73, 11, 87), SIMD3(73, 3, 87),
        SIMD3(70, -12, 87), SIMD3(67, -20, 90), SIMD3(-20, 76, 90), SIMD3(-8, 74, 90), SIMD3(0, 72, 90),
        SIMD3(10, 71, 89), SIMD3(23, 70, 87), SIMD3(32, 64, 85), SIMD3(40, 58, 84), SIMD3(48, 50, 83),
        SIMD3(54, 42, 82), SIMD3(56, 34, 82), SIMD3(58, 26, 82), SIMD3(60, 16, 82), SIMD3(59, 6, 81), SIMD3(58, -2, 80),
        SIMD3(57, -10, 79), SIMD3(54, -18, 78), SIMD3(42, -32, 80), SIMD3(36, -40, 78), SIMD3(68.4, 10.88, 82.08),
        SIMD3(68.51, 8.64, 85.14), SIMD3(68.66, 6.38, 88.78), SIMD3(68.73, 5.1, 84.47), SIMD3(68.82, 4.79, 80.52),
        SIMD3(68.77, 6.11, 85.37), SIMD3(68.67, 7.99, 90.24), SIMD3(68.55, 9.54, 87.36), SIMD3(0, 0, -5),
        SIMD3(0, 0, -5), SIMD3(0, 0, -5), SIMD3(0, 0, -5), SIMD3(69, -17.63, 93.77), SIMD3(69, -17.08, 89.82),
        SIMD3(69, -18.4, 90.7), SIMD3(69, -18.34, 94.32), SIMD3(69, -18.3, 97.98), SIMD3(45.04, -59.02, 92.24),
        SIMD3(50.68, -54.7, 91.96), SIMD3(56.57, -47.72, 91.65), SIMD3(61.75, -38.75, 91.38),
        SIMD3(65.55, -28.76, 91.24), SIMD3(67.79, -18.9, 91.22), SIMD3(68.6, -9.52, 91.23), SIMD3(68.08, 0.18, 91.32),
        SIMD3(66.14, 9.79, 91.44), SIMD3(62.77, 18.91, 91.65), SIMD3(58.29, 27.11, 92),
    ]
}
