// SPDX-License-Identifier: GPL-2.0-or-later
// spawn_temp_t of id's game/g_local.h.

/// What a map says about an entity that only matters while the entity is made (`spawn_temp_t`).
///
/// ```swift
/// if world.spawnKeys.lip == 0 { world.spawnKeys.lip = 8 }
/// ```
public struct SpawnKeys: Sendable, Codable {
    /// The map that comes next, which only the first entity says (`nextmap`).
    public var nextMap: String?

    /// The sky, which only the first entity says (`sky`).
    public var sky: String?

    /// How fast the sky turns (`skyrotate`).
    public var skyRotation: Float = 0

    /// Around what the sky turns (`skyaxis`).
    public var skyAxis = SIMD3<Float>.zero

    /// How much of a mover is still seen when it has moved (`lip`).
    public var lip: Int32 = 0

    /// How far a door turns (`distance`).
    public var distance: Int32 = 0

    /// How far a platform sinks, or how high a monster jumps (`height`).
    public var height: Int32 = 0

    /// The name of a sound (`noise`).
    public var noise: String?

    /// How long a timer waits before it begins (`pausetime`).
    public var pauseTime: Float = 0

    /// The name of an item (`item`).
    public var item: String?

    /// How strong the gravity is, as text (`gravity`).
    public var gravity: String?

    /// How far a turret turns to one side (`minyaw`).
    public var minimumYaw: Float = 0

    /// How far a turret turns to the other side (`maxyaw`).
    public var maximumYaw: Float = 0

    /// How far a turret turns up (`minpitch`).
    public var minimumPitch: Float = 0

    /// How far a turret turns down (`maxpitch`).
    public var maximumPitch: Float = 0

    /// Creates the keys of an entity of which the map says nothing.
    public init() {}
}
