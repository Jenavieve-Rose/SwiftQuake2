// SPDX-License-Identifier: GPL-2.0-or-later
// The variables of FS_InitFilesystem in id's qcommon/files.c.
public import Foundation
public import Quake2Commands

/// The places on the Mac that the game's files come from and go to.
///
/// id's code writes into the folder that it reads. The port never does: what it writes goes to a folder of its own,
/// which is part of the search path, so that a written file is found again as in the original.
///
/// ```swift
/// let folders = try GameFolders(data: URL(filePath: "/Games/Quake2"), writeRoot: applicationSupport)
/// ```
public struct GameFolders: Sendable {
    /// The player's data folder, which holds `baseq2` (`basedir`).
    public let data: DataFolder

    /// A second folder that is searched after the first, such as a CD's (`cddir`).
    public let disc: DataFolder?

    /// The write folder, or `nil` if nothing is written.
    public let writable: WritableLocation?

    /// Creates a set of folders.
    ///
    /// - Parameters:
    ///   - data: The player's data folder.
    ///   - disc: The folder that is searched after it.
    ///   - writeRoot: The place of the write folder, which is made if it doesn't exist.
    /// - Throws: ``WriteError`` if the write folder can't be made, or lies in a data folder or around one.
    public init(data: DataFolder, disc: DataFolder? = nil, writeRoot: URL? = nil) throws(WriteError) {
        self.data = data
        self.disc = disc
        guard let writeRoot else {
            writable = nil
            return
        }
        writable = try WritableLocation(writeRoot, dataFolders: [data.url] + (disc.map { [$0.url] } ?? []))
    }

    /// Creates a set of folders without a second data folder.
    ///
    /// - Parameters:
    ///   - data: The place of the player's data folder.
    ///   - writeRoot: The place of the write folder, which is made if it doesn't exist.
    /// - Throws: ``WriteError`` if the write folder can't be made, or lies in the data folder or around it.
    public init(data: URL, writeRoot: URL? = nil) throws(WriteError) {
        try self.init(data: DataFolder(data), writeRoot: writeRoot)
    }

    /// Creates the set that the variables `basedir` and `cddir` name.
    ///
    /// The command line sets them before the file system starts. From then on they can't be changed.
    ///
    /// - Parameters:
    ///   - variables: The console variables, which get these two if they don't have them.
    ///   - defaultData: The data folder if `basedir` isn't set.
    ///   - writeRoot: The place of the write folder, which is made if it doesn't exist.
    /// - Throws: ``WriteError`` if the write folder can't be made, or lies in a data folder or around one.
    public init(
        variables: inout ConsoleVariables, defaultData: URL, writeRoot: URL? = nil
    ) throws(WriteError) {
        variables.register("basedir", default: DataFolder(defaultData).label, flags: .writeProtected)
        variables.register("cddir", default: "", flags: .writeProtected)
        let data = variables["basedir"]?.text ?? ""
        let disc = variables["cddir"]?.text ?? ""
        try self.init(
            data: data.isEmpty ? DataFolder(defaultData) : DataFolder(URL(filePath: data)),
            disc: disc.isEmpty ? nil : DataFolder(URL(filePath: disc)), writeRoot: writeRoot)
    }

    /// Every folder that a game file may lie in, the data folder first.
    var all: [DataFolder] {
        [data] + [disc, writable?.folder].compactMap { $0 }
    }
}
