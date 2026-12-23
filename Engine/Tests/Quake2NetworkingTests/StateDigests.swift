// SPDX-License-Identifier: GPL-2.0-or-later
// What the reference's network_deltas.c adds of a state to a digest.
import Quake2Collision
import Quake2Networking
import Quake2TestSupport

extension CaptureDigest {
    /// Adds the components of a vector.
    ///
    /// - Parameter vector: The vector.
    private mutating func add(_ vector: SIMD3<Int16>) {
        for axis in 0..<3 { add(Int(vector[axis])) }
    }

    /// Adds every value of an entity (`add_entity`).
    ///
    /// - Parameter state: The entity.
    mutating func add(_ state: EntityState) {
        add(state.number.index)
        add(state.origin)
        add(state.angles)
        add(state.oldOrigin)
        for model in [state.model, state.model2, state.model3, state.model4] { add(Int(model.rawValue)) }
        add(Int(state.frame))
        add(Int(state.skin))
        add(Int(state.effects.rawValue))
        add(Int(state.renderFlags.rawValue))
        add(Int(state.solid))
        add(Int(state.sound.rawValue))
        add(Int(state.event.rawValue))
    }

    /// Adds every value of a player (`add_player`).
    ///
    /// - Parameter state: The player.
    mutating func add(_ state: PlayerState) {
        add(Int(state.movement.kind.rawValue))
        for axis in 0..<3 {
            add(Int(state.movement.origin[axis]))
            add(Int(state.movement.velocity[axis]))
            add(Int(state.movement.angleOffsets[axis]))
        }
        add(Int(state.movement.flags.rawValue))
        add(Int(state.movement.timer))
        add(Int(state.movement.gravity))
        add(state.viewAngles)
        add(state.viewOffset)
        add(state.kickAngles)
        add(state.gunAngles)
        add(state.gunOffset)
        add(Int(state.gunModel.rawValue))
        add(Int(state.gunFrame))
        for index in 0..<4 { add(state.blend[index]) }
        add(state.fieldOfView)
        add(Int(state.viewFlags.rawValue))
        for index in 0..<PlayerState.statisticCount { add(Int(state.statistics[index])) }
    }

    /// Adds every value of a command (`add_command`).
    ///
    /// - Parameter command: The command.
    mutating func add(_ command: UserCommand) {
        add(command.angles)
        add(SIMD3(command.forward, command.side, command.up))
        for value in [command.buttons, command.impulse, command.milliseconds, command.lightLevel] { add(Int(value)) }
    }
}
