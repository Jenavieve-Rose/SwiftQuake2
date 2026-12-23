// SPDX-License-Identifier: GPL-2.0-or-later
// The seeded states of the reference's network_deltas.c, and what it adds of them to a digest.
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

/// The states of the reference's program, which come from the same generator.
extension SeededGenerator {
    /// Returns a choice in which each bit is set one time in four (`choose`).
    ///
    /// - Returns: The bits.
    mutating func choice() -> UInt64 {
        let first = next()
        return first & next()
    }

    /// Returns a 16-bit number with any bits.
    ///
    /// - Returns: The number.
    mutating func short() -> Int16 {
        Int16(truncatingIfNeeded: next())
    }

    /// Returns three 16-bit numbers with any bits (`random_shorts`).
    ///
    /// - Returns: The numbers.
    mutating func shorts() -> SIMD3<Int16> {
        let x = short()
        let y = short()
        return SIMD3(x, y, short())
    }

    /// Returns a number that needs one, two or four bytes (`random_size`).
    ///
    /// - Parameters:
    ///   - narrow: One more than the largest number of one byte.
    ///   - wide: One more than the largest number of two bytes.
    ///   - whole: The bits that the largest numbers can have.
    /// - Returns: The number.
    private mutating func sized(narrow: Int, wide: Int, whole: UInt32) -> UInt32 {
        switch number(below: 3) {
        case 0: UInt32(number(below: narrow))
        case 1: UInt32(number(below: wide))
        default: UInt32(truncatingIfNeeded: next()) & whole
        }
    }

    /// Returns an entity with any values (`random_entity`).
    ///
    /// - Returns: The entity, still without a number of its own.
    mutating func entity() -> EntityState {
        var state = EntityState(number: .world)
        state.origin = vector(from: -4096, to: 4096)
        state.angles = vector(from: -360, to: 360)
        state.oldOrigin = vector(from: -4096, to: 4096)
        state.model = ModelIndex(rawValue: UInt8(number(below: 256)))
        state.model2 = ModelIndex(rawValue: UInt8(number(below: 256)))
        state.model3 = ModelIndex(rawValue: UInt8(number(below: 256)))
        state.model4 = ModelIndex(rawValue: UInt8(number(below: 256)))
        state.frame = UInt16(sized(narrow: 200, wide: 32_768, whole: 0x7FFF))
        state.skin = sized(narrow: 256, wide: 65_536, whole: .max)
        state.effects = EntityEffects(rawValue: sized(narrow: 256, wide: 32_768, whole: .max))
        state.renderFlags = RenderFlags(rawValue: sized(narrow: 256, wide: 32_768, whole: 0x3FFFF))
        state.solid = UInt16(number(below: 65_536))
        state.sound = SoundIndex(rawValue: UInt8(number(below: 256)))
        let hasEvent = number(below: 2) != 0
        state.event = EntityEvent(rawValue: hasEvent ? UInt8(number(below: 256)) : 0)
        return state
    }

    /// Changes some of an entity's values (`change_entity`).
    ///
    /// - Parameter state: The entity.
    mutating func change(_ state: inout EntityState) {
        let other = entity()
        let choice = choice()
        for axis in 0..<3 {
            if choice.has(axis) { state.origin[axis] = other.origin[axis] }
            if choice.has(3 + axis) { state.angles[axis] = other.angles[axis] }
        }
        if choice.has(6) { state.oldOrigin = other.oldOrigin }
        if choice.has(7) { state.model = other.model }
        if choice.has(8) { state.model2 = other.model2 }
        if choice.has(9) { state.model3 = other.model3 }
        if choice.has(10) { state.model4 = other.model4 }
        if choice.has(11) { state.frame = other.frame }
        if choice.has(12) { state.skin = other.skin }
        if choice.has(13) { state.effects = other.effects }
        if choice.has(14) { state.renderFlags = other.renderFlags }
        if choice.has(15) { state.solid = other.solid }
        if choice.has(16) { state.sound = other.sound }
        if choice.has(17) { state.event = other.event }
    }

    /// Returns a player with any values (`random_player`).
    ///
    /// - Returns: The player.
    mutating func player() -> PlayerState {
        var state = PlayerState()
        state.movement.kind = MovementState.Kind(rawValue: UInt8(number(below: 5))) ?? .normal
        state.movement.origin = shorts()
        state.movement.velocity = shorts()
        state.movement.timer = UInt8(number(below: 256))
        state.movement.flags = MovementState.Flags(rawValue: UInt8(number(below: 128)))
        state.movement.gravity = short()
        state.movement.angleOffsets = shorts()
        state.viewAngles = vector(from: -360, to: 360)
        state.viewOffset = vector(from: -32, to: 31.75)
        state.kickAngles = vector(from: -60, to: 60)
        state.gunAngles = vector(from: -20, to: 20)
        state.gunOffset = vector(from: -20, to: 20)
        state.gunModel = ModelIndex(rawValue: UInt8(number(below: 256)))
        state.gunFrame = UInt8(number(below: 256))
        for index in 0..<4 { state.blend[index] = number(from: 0, to: 1) }
        state.fieldOfView = Float(number(below: 160) + 1)
        state.viewFlags = ViewFlags(rawValue: UInt8(number(below: 16)))
        for index in 0..<PlayerState.statisticCount { state.statistics[index] = short() }
        return state
    }

    /// Changes some of a player's values (`change_player`).
    ///
    /// - Parameter state: The player.
    mutating func change(_ state: inout PlayerState) {
        let other = player()
        let choice = choice()
        if choice.has(0) { state.movement.kind = other.movement.kind }
        if choice.has(1) { state.movement.origin.x = other.movement.origin.x }
        if choice.has(2) { state.movement.velocity.z = other.movement.velocity.z }
        if choice.has(3) { state.movement.timer = other.movement.timer }
        if choice.has(4) { state.movement.flags = other.movement.flags }
        if choice.has(5) { state.movement.gravity = other.movement.gravity }
        if choice.has(6) { state.movement.angleOffsets.y = other.movement.angleOffsets.y }
        if choice.has(7) { state.viewAngles = other.viewAngles }
        if choice.has(8) { state.viewOffset = other.viewOffset }
        if choice.has(9) { state.kickAngles = other.kickAngles }
        if choice.has(10) { state.gunAngles = other.gunAngles }
        if choice.has(11) { state.gunOffset = other.gunOffset }
        if choice.has(12) { state.gunModel = other.gunModel }
        if choice.has(13) { state.gunFrame = other.gunFrame }
        if choice.has(14) { state.blend.w = other.blend.w }
        if choice.has(15) { state.fieldOfView = other.fieldOfView }
        if choice.has(16) { state.viewFlags = other.viewFlags }
        for index in 0..<PlayerState.statisticCount where choice.has(32 + index) {
            state.statistics[index] = other.statistics[index]
        }
    }

    /// Returns a command with any values (`random_command`).
    ///
    /// - Returns: The command.
    mutating func command() -> UserCommand {
        var command = UserCommand()
        command.angles = shorts()
        command.forward = short()
        command.side = short()
        command.up = short()
        command.buttons = UInt8(truncatingIfNeeded: next())
        command.impulse = UInt8(truncatingIfNeeded: next())
        command.milliseconds = UInt8(truncatingIfNeeded: next())
        command.lightLevel = UInt8(truncatingIfNeeded: next())
        return command
    }
}

extension UInt64 {
    /// Returns whether a bit is set.
    ///
    /// - Parameter bit: The bit's position, from 0.
    /// - Returns: `true` if it is.
    fileprivate func has(_ bit: Int) -> Bool {
        self >> UInt64(bit) & 1 != 0
    }
}
