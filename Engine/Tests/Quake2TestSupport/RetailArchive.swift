// SPDX-License-Identifier: GPL-2.0-or-later

/// One of id's archives, as sold, with what identifies it.
///
/// The tests' expected numbers were measured from these exact files. ``RetailData`` compares the player's
/// copies with ``identified`` before any test uses them, so a patched or damaged archive can't make a test
/// pass or fail for the wrong reason.
///
/// ```swift
/// for archive in RetailArchive.identified where archive.path.hasPrefix("baseq2/") {
///     print(archive.path, archive.byteCount)
/// }
/// ```
public struct RetailArchive: Sendable, Hashable {
    /// The archive's path below the data folder, such as `baseq2/pak0.pak`.
    public let path: String

    /// The archive's size in bytes.
    public let byteCount: Int

    /// The SHA-256 of the archive's bytes, as 64 lower-case hexadecimal digits.
    public let sha256: String

    /// Creates a description of an archive.
    ///
    /// Tests of ``RetailData`` describe small files of their own this way.
    ///
    /// - Parameters:
    ///   - path: The archive's path below the data folder.
    ///   - byteCount: Its size in bytes.
    ///   - sha256: Its SHA-256, as 64 lower-case hexadecimal digits.
    public init(path: String, byteCount: Int, sha256: String) {
        self.path = path
        self.byteCount = byteCount
        self.sha256 = sha256
    }

    /// The five archives of *Quake II*, *The Reckoning* and *Ground Zero*, measured on 22 December 2026.
    public static let identified: [RetailArchive] = [
        RetailArchive(
            path: "baseq2/pak0.pak", byteCount: 183_997_730,
            sha256: "1ce99eb11e7e251ccdf690858effba79836dbe5e32a4083ad00a13ecda491679"),
        RetailArchive(
            path: "baseq2/pak1.pak", byteCount: 12_992_754,
            sha256: "678210ecd1b27dde1c645660333a1a7b139d849425793859657f804d379b62ad"),
        RetailArchive(
            path: "baseq2/pak2.pak", byteCount: 45_055,
            sha256: "cb88d584ef939d08e24433a6cf86274737303fac2bbd94415927a75e6b269dd8"),
        RetailArchive(
            path: "xatrix/pak0.pak", byteCount: 93_310_499,
            sha256: "a0fb86664204a208cd812798b5152515e8fe07697aaba1e0b48f78e6ef387ef0"),
        RetailArchive(
            path: "rogue/pak0.pak", byteCount: 109_117_652,
            sha256: "9de07d2722c7667c681319163edfd8dcd58e0640f8a4aa0c5917a9b19d8be02e"),
    ]
}
