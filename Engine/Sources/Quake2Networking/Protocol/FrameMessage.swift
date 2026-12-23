// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseFrame of id's client/cl_ents.c, and SV_WriteFrameToClient of server/sv_ents.c.
import Quake2Foundation

/// Everything that a client sees at one moment, described from a frame that it already has (`svc_frame`).
///
/// ```swift
/// let player = frame.player.applied(to: old.player)
/// let entities = try EntityChange.apply(frame.entities, to: old.entities, baselines: baselines)
/// ```
public struct FrameMessage: Sendable, Hashable {
    /// The frame's number.
    ///
    /// There are ten each second.
    public let number: Int32

    /// The frame that this one is described from.
    ///
    /// If it isn't above 0, everything is described from nothing.
    public let base: Int32

    /// How many frames the server left out before this one to save bandwidth.
    public let suppressedCount: UInt8

    /// Which areas of the map can be seen, one bit for each.
    ///
    /// There are at most 32 bytes.
    public let areas: [UInt8]

    /// What has changed about the player.
    public let player: PlayerDelta

    /// What has changed about the entities, in the order of their numbers.
    public let entities: [EntityChange]

    /// Creates a frame.
    ///
    /// - Parameters:
    ///   - number: The frame's number.
    ///   - base: The frame that it is described from, or -1.
    ///   - suppressedCount: How many frames were left out before it.
    ///   - areas: Which areas can be seen.
    ///   - player: What has changed about the player.
    ///   - entities: What has changed about the entities, in the order of their numbers.
    public init(
        number: Int32, base: Int32, suppressedCount: UInt8 = 0, areas: [UInt8], player: PlayerDelta,
        entities: [EntityChange]
    ) {
        self.number = number
        self.base = base
        self.suppressedCount = suppressedCount
        self.areas = areas
        self.player = player
        self.entities = entities
    }

    /// Reads a frame behind its first byte.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - version: The server's protocol.
    /// - Throws: `MalformedDataError` if there is anything in it that isn't allowed.
    init(from message: inout MessageReader, version: ProtocolVersion) throws(MalformedDataError) {
        number = try message.readInteger(as: Int32.self)
        base = try message.readInteger(as: Int32.self)
        suppressedCount = version.hasSuppressedCount ? try message.readInteger(as: UInt8.self) : 0
        let areaCount = Int(try message.readInteger(as: UInt8.self))
        guard areaCount <= MessageLimits.areaByteCount else { throw message.malformed("\(areaCount) bytes of areas") }
        areas = try message.readBytes(areaCount)
        try message.expect(.playerInfo)
        player = try message.readPlayerDelta()
        try message.expect(.entities)
        entities = try message.readEntityChanges(isWhole: base <= 0)
    }

    /// Writes the frame behind its first byte.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - version: The protocol.
    func write(to message: inout MessageWriter, version: ProtocolVersion) {
        message.write(number)
        message.write(base)
        if version.hasSuppressedCount { message.write(suppressedCount) }
        message.write(UInt8(truncatingIfNeeded: areas.count))
        message.write(contentsOf: areas)
        message.write(ServerMessage.Kind.playerInfo.rawValue)
        player.write(to: &message)
        message.write(ServerMessage.Kind.entities.rawValue)
        for change in entities { message.write(change) }
        message.write(Self.endOfEntities)
    }

    /// What ends the list of entities: no bits, and the number 0.
    private static let endOfEntities: Int16 = 0
}

extension MessageReader {
    /// Reads the byte that begins a part of a frame.
    ///
    /// - Parameter kind: Which part has to come.
    /// - Throws: `MalformedDataError` if something else comes.
    fileprivate mutating func expect(_ kind: ServerMessage.Kind) throws(MalformedDataError) {
        let number = try readInteger(as: UInt8.self)
        guard number == kind.rawValue else { throw malformed("message \(number) instead of \(kind.rawValue)") }
    }

    /// Reads what a frame says about the entities (`CL_ParsePacketEntities`).
    ///
    /// - Parameter isWhole: Whether the frame is described from nothing, so that nothing can be gone.
    /// - Returns: The changes in the order of the entities' numbers.
    /// - Throws: `MalformedDataError` if they are in another order, or something else isn't allowed.
    fileprivate mutating func readEntityChanges(isWhole: Bool) throws(MalformedDataError) -> [EntityChange] {
        var changes: [EntityChange] = []
        var last = EntityNumber.world
        while let change = try readEntityChange() {
            guard change.number > last else { throw malformed("entity \(change.number.index) is out of order") }
            if isWhole, case .removed(let number) = change {
                throw malformed("entity \(number.index) is gone, but was never there")
            }
            last = change.number
            changes.append(change)
        }
        return changes
    }
}
