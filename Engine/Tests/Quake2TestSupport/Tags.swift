// SPDX-License-Identifier: GPL-2.0-or-later
import Testing

extension Tag {
    /// Marks a test that reads the player's own game data; it is skipped on a Mac without it.
    @Tag public static var retailData: Self

    /// Marks a test that compares the port with a capture from the reference build.
    @Tag public static var parity: Self

    /// Marks a test that draws with the GPU.
    @Tag public static var gpu: Self

    /// Marks a test that plays through a real audio device.
    @Tag public static var audioDevice: Self

    /// Marks a test that takes more than a few seconds and runs once for each gate.
    @Tag public static var long: Self
}
