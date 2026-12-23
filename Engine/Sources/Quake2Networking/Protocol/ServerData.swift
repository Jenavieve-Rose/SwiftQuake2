// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseServerData and CL_ParseDownload of id's client/cl_parse.c, and PROTOCOL_VERSION of qcommon.h.
import Quake2Foundation

/// The number of the protocol that a server or a demo speaks.
///
/// ```swift
/// ProtocolVersion.current.rawValue  // 34
/// ```
public struct ProtocolVersion: RawRepresentable, Sendable, Hashable {
    /// The number.
    public let rawValue: Int32

    /// The protocol of versions 3.15 to 3.20, and the only one for a game over the network.
    public static let current = ProtocolVersion(rawValue: 34)

    /// The numbers that a demo can have.
    ///
    /// The demos on the CDs are of protocols 26, 32 and 34.
    static let recorded: ClosedRange<Int32> = 26...34

    /// The protocol of the first release, whose frames don't say how many others were left out.
    private static let first = ProtocolVersion(rawValue: 26)

    /// Creates a version from its number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// Whether a frame says how many others the server left out.
    var hasSuppressedCount: Bool {
        self != Self.first
    }
}

/// What a server says first about a map (`svc_serverdata`).
///
/// ```swift
/// if data.playerIndex == nil { showPicture(data.mapName) }
/// ```
public struct ServerData: Sendable, Hashable {
    /// The server's protocol.
    public let version: ProtocolVersion

    /// A number that is another for every map, so that an answer to an old one is noticed.
    public let serverCount: Int32

    /// Whether this is a demo, in which nobody plays (`attractloop`).
    public let isRecorded: Bool

    /// The folder of the game, or nothing for *Quake II* itself.
    public let gameFolder: String

    /// Which player the client is, from 0, or `nil` if there is only a film or a picture to show.
    public let playerIndex: Int?

    /// What the map calls itself, or the name of the film or the picture.
    public let mapName: String

    /// Creates the message.
    ///
    /// - Parameters:
    ///   - version: The server's protocol.
    ///   - serverCount: A number that is another for every map.
    ///   - isRecorded: Whether this is a demo.
    ///   - gameFolder: The folder of the game.
    ///   - playerIndex: Which player the client is, or `nil` for a film or a picture.
    ///   - mapName: What the map calls itself, or the name of the film or the picture.
    public init(
        version: ProtocolVersion, serverCount: Int32, isRecorded: Bool, gameFolder: String, playerIndex: Int?,
        mapName: String
    ) {
        self.version = version
        self.serverCount = serverCount
        self.isRecorded = isRecorded
        self.gameFolder = gameFolder
        self.playerIndex = playerIndex
        self.mapName = mapName
    }

    /// Reads the message behind its first byte.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such player, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        version = ProtocolVersion(rawValue: try message.readInteger(as: Int32.self))
        serverCount = try message.readInteger(as: Int32.self)
        isRecorded = try message.readInteger(as: UInt8.self) != 0
        gameFolder = try message.readText()
        let index = Int(try message.readInteger(as: Int16.self))
        guard -1..<MessageLimits.playerCount ~= index else { throw message.malformed("there is no player \(index)") }
        playerIndex = index < 0 ? nil : index
        mapName = try message.readText()
    }

    /// Writes the message behind its first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        message.write(version.rawValue)
        message.write(serverCount)
        message.write(UInt8(isRecorded ? 1 : 0))
        message.write(gameFolder)
        message.write(Int16(truncatingIfNeeded: playerIndex ?? -1))
        message.write(mapName)
    }
}

/// A piece of a file that the client asked for (`svc_download`).
///
/// ```swift
/// message.write(.download(.missing))
/// ```
public struct DownloadPiece: Sendable, Hashable {
    /// The bytes, or `nil` if the server doesn't have the file or doesn't give it.
    public let bytes: [UInt8]?

    /// How much of the file the client has with this piece, from 0 to 100.
    public let percent: UInt8

    /// The answer when there is no such file.
    public static let missing = DownloadPiece(bytes: nil, percent: 0)

    /// The size that says that there is no file.
    private static let missingSize: Int16 = -1

    /// Creates a piece.
    ///
    /// - Parameters:
    ///   - bytes: The bytes, or `nil` if there is no such file.
    ///   - percent: How much of the file the client has with this piece.
    public init(bytes: [UInt8]?, percent: UInt8) {
        self.bytes = bytes
        self.percent = percent
    }

    /// Reads a piece behind its first byte.
    ///
    /// id's client believed any size, and wrote what was behind the packet in its memory to the file (bug B-5.4).
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if the size is wrong, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        let size = try message.readInteger(as: Int16.self)
        percent = try message.readInteger(as: UInt8.self)
        guard size >= Self.missingSize else { throw message.malformed("a piece of \(size) bytes") }
        bytes = size == Self.missingSize ? nil : try message.readBytes(Int(size))
    }

    /// Writes the piece behind its first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        message.write(bytes.map { Int16(truncatingIfNeeded: $0.count) } ?? Self.missingSize)
        message.write(percent)
        message.write(contentsOf: bytes ?? [])
    }
}
