// SPDX-License-Identifier: GPL-2.0-or-later

/// A reason why the player's data can't be used by the tests.
///
/// ``RetailData/open(at:expecting:)`` throws it. A missing folder is normal on a machine without the game;
/// a missing or changed archive means that the folder isn't a complete retail copy.
///
/// ```swift
/// #expect(throws: RetailDataError.archiveMissing("baseq2/pak1.pak")) {
///     try RetailData.open(at: folder)
/// }
/// ```
public enum RetailDataError: Error, Hashable {
    /// No data folder was found: neither `SWIFTQUAKE2_DATA` nor a `Game2` folder above the project.
    case folderNotFound

    /// The archive at the given path below the data folder is missing.
    case archiveMissing(String)

    /// The archive at the given path has another size or other bytes than the one that was sold.
    case archiveChanged(String)
}
