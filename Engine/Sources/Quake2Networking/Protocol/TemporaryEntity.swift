// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseTEnt and the functions that it calls, of id's client/cl_tent.c.
import Quake2Foundation

/// Something that the client shows by itself for a short time, such as an explosion or a beam (`svc_temp_entity`).
///
/// Each kind uses some of the values, which its ``Kind/layout`` names. The others mean nothing.
///
/// ```swift
/// var blood = TemporaryEntity(.blood)
/// blood.position = place
/// blood.direction = normal
/// ```
public struct TemporaryEntity: Sendable, Hashable {
    /// One of the values that a message can have.
    public enum Value: Sendable {
        /// ``TemporaryEntity/count``.
        case count

        /// ``TemporaryEntity/position``.
        case position

        /// ``TemporaryEntity/end``.
        case end

        /// ``TemporaryEntity/offset``.
        case offset

        /// ``TemporaryEntity/direction``.
        case direction

        /// ``TemporaryEntity/color``.
        case color

        /// ``TemporaryEntity/entity``.
        case entity

        /// ``TemporaryEntity/otherEntity``.
        case otherEntity

        /// ``TemporaryEntity/magnitude``.
        case magnitude

        /// ``TemporaryEntity/identifier``.
        case identifier

        /// ``TemporaryEntity/duration``, but only of an effect that ``TemporaryEntity/lasts``.
        case duration
    }

    /// What it is.
    public let kind: Kind

    /// How many particles there are.
    public var count: UInt8 = 0

    /// Where it is, or where it begins.
    public var position = SIMD3<Float>.zero

    /// Where it ends.
    ///
    /// For the blue hyperblaster, which way the particles fly.
    public var end = SIMD3<Float>.zero

    /// From where on the entity a cable starts.
    public var offset = SIMD3<Float>.zero

    /// Which way it goes.
    ///
    /// It is sent as the nearest of 162 directions.
    public var direction = SIMD3<Float>.zero

    /// A color of the palette.
    ///
    /// For a splash, what kind of liquid or sparks it is.
    public var color: UInt8 = 0

    /// The entity that a beam or a light belongs to.
    public var entity = EntityNumber.world

    /// The entity that lightning strikes.
    public var otherEntity = EntityNumber.world

    /// How fast steam goes.
    public var magnitude: Int16 = 0

    /// A number for an effect that goes on, so that it can be told from others, or -1 for steam that is only a puff.
    ///
    /// It isn't the number of an entity, and any value is allowed.
    public var identifier: Int16 = 0

    /// How many milliseconds steam goes on.
    public var duration: Int32 = 0

    /// Whether the effect goes on for its ``duration``, as steam with an ``identifier`` does.
    public var lasts: Bool {
        identifier != -1
    }

    /// Creates an effect of a kind, with nothing else set.
    ///
    /// - Parameter kind: What it is.
    public init(_ kind: Kind) {
        self.kind = kind
    }

    /// Reads an effect behind the message's first byte.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such kind, entity or direction, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        let number = try message.readInteger(as: UInt8.self)
        guard let kind = Kind(rawValue: number), !kind.layout.isEmpty else {
            throw message.malformed("there is no temporary entity \(number)")
        }
        self.init(kind)
        for value in kind.layout {
            switch value {
            case .count: count = try message.readInteger(as: UInt8.self)
            case .position: position = try message.readPosition()
            case .end: end = try message.readPosition()
            case .offset: offset = try message.readPosition()
            case .direction: direction = try message.readDirection()
            case .color: color = try message.readInteger(as: UInt8.self)
            case .entity: entity = try message.readEntityNumber()
            case .otherEntity: otherEntity = try message.readEntityNumber()
            case .magnitude: magnitude = try message.readInteger(as: Int16.self)
            case .identifier: identifier = try message.readInteger(as: Int16.self)
            case .duration: if lasts { duration = try message.readInteger(as: Int32.self) }
            }
        }
    }

    /// Writes the effect behind the message's first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        message.write(kind.rawValue)
        for value in kind.layout {
            switch value {
            case .count: message.write(count)
            case .position: message.writePosition(position)
            case .end: message.writePosition(end)
            case .offset: message.writePosition(offset)
            case .direction: message.writeDirection(direction)
            case .color: message.write(color)
            case .entity: message.write(entity)
            case .otherEntity: message.write(otherEntity)
            case .magnitude: message.write(magnitude)
            case .identifier: message.write(identifier)
            case .duration: if lasts { message.write(duration) }
            }
        }
    }
}
