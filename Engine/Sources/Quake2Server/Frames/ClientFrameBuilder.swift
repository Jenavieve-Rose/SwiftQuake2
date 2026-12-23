// SPDX-License-Identifier: GPL-2.0-or-later
// SV_BuildClientFrame, SV_FatPVS and SV_WriteFrameToClient of id's server/sv_ents.c.
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The level at the end of a frame, from which every player's view is made.
///
/// It is a copy, so the views can be made side by side (design doc, D-11).
struct FrameScene: Sendable {
    /// The map with every entity.
    let world: ServerWorld

    /// Which areas of the map have an open way between them.
    let areas: AreaConnections

    /// How many places for entities there are.
    let entityCount: Int

    /// What each entity is like when it comes into view.
    let baselines: EntityBaselines

    /// The frame's number.
    let number: Int32

    /// The server's time.
    let time: Int32

    /// How many can play.
    let playerLimit: Int

    /// Whether something that only makes a sound is sent to those who could hear it, and not only see it.
    let sendsAudible: Bool
}

/// Makes what one player sees, and describes it from what the player's machine has already.
///
/// It only reads the scene and the player's place, and returns everything new, so any number can work at once.
///
/// ```swift
/// let built = ClientFrameBuilder(scene: scene).build(for: client, player: engine[player: client.entity])
/// client.frames[Int(scene.number) & ClientFrame.mask] = built.frame
/// ```
struct ClientFrameBuilder: Sendable {
    /// A frame that is ready.
    struct Output: Sendable {
        /// The frame, to describe later ones from.
        let frame: ClientFrame

        /// The message, which is empty if it didn't fit.
        let message: [UInt8]

        /// Whether the messages that may be lost were too long, and were left out.
        let leftOutDatagram: Bool

        /// Whether the whole frame was too long, and was left out (bug B-6.22, kept).
        let isTooLong: Bool
    }

    /// How far around the eye is looked, because the client moves the view between two frames.
    private static let margin: Float = 8

    /// The most leafs around the eye.
    private static let leafLimit = 64

    /// The distance beyond which something that can only be heard isn't sent.
    private static let hearingDistance: Float = 400

    /// The age from which a frame isn't described from any more, because it may soon be overwritten.
    private static let oldestBase = Int32(ClientFrame.backupCount - 3)

    /// The level.
    let scene: FrameScene

    /// Makes the message of a frame (`SV_SendClientDatagram`).
    ///
    /// - Parameters:
    ///   - client: The player's place.
    ///   - player: What the game says of the player, or `nil` if it hasn't set the player up. Then the frame that was
    ///     in the same place before goes out again.
    /// - Returns: The frame and its message.
    func build(for client: ServerClient, player: SharedPlayer?) -> Output {
        let last = client.frames[Int(scene.number) & ClientFrame.mask]
        let frame = player.map { self.frame(for: client.entity, seeing: $0.state) } ?? last
        // The frame may be one that the client is described from, and is then the new one already, as in id's code.
        let hasBase = client.lastFrame > 0 && scene.number &- client.lastFrame < Self.oldestBase
        let isSamePlace = Int(client.lastFrame) & ClientFrame.mask == Int(scene.number) & ClientFrame.mask
        let base = isSamePlace ? frame : client.frames[Int(client.lastFrame) & ClientFrame.mask]
        let entities = EntityChange.changes(
            from: hasBase ? base.entities : [], to: frame.entities, baselines: scene.baselines,
            playerLimit: scene.playerLimit)
        var writer = MessageWriter()
        writer.write(
            .frame(
                FrameMessage(
                    number: scene.number, base: hasBase ? client.lastFrame : -1,
                    suppressedCount: UInt8(truncatingIfNeeded: client.suppressedCount), areas: frame.areas,
                    player: PlayerDelta(from: hasBase ? base.player : PlayerState(), to: frame.player),
                    entities: entities)))
        if !client.datagram.hasOverflowed { writer.write(contentsOf: client.datagram.bytes) }
        return Output(
            frame: frame, message: writer.hasOverflowed ? [] : writer.bytes,
            leftOutDatagram: client.datagram.hasOverflowed, isTooLong: writer.hasOverflowed)
    }

    /// Finds what a player sees (`SV_BuildClientFrame`).
    ///
    /// - Parameters:
    ///   - viewer: The player's entity.
    ///   - state: The player.
    /// - Returns: The frame.
    private func frame(for viewer: EntityNumber, seeing state: PlayerState) -> ClientFrame {
        let map = scene.world.map
        let eye = SIMD3<Float>(state.movement.origin) * 0.125 + state.viewOffset
        let leaf = map.leafs[map.leaf(at: eye)]
        let view = View(
            viewer: viewer, eye: eye, area: leaf.area, visible: visibleClusters(around: eye),
            audible: map.clusters(from: leaf.cluster, by: .hearing))
        var frame = ClientFrame()
        frame.sentTime = scene.time
        frame.areas = scene.areas.bits(from: leaf.area)
        frame.player = state
        for index in 1..<max(scene.entityCount, 1) {
            guard let number = EntityNumber(index), isInView(number, view) else { continue }
            var entity = scene.world[number].state
            entity.number = number
            // A player's own missiles don't stand in the way.
            if scene.world.entity(scene.world[number].owner) == viewer { entity.solid = 0 }
            frame.entities.append(entity)
        }
        return frame
    }

    // MARK: What is in view

    /// Where a player looks from, and what can be noticed there.
    private struct View {
        /// The player's entity.
        let viewer: EntityNumber

        /// The eye.
        let eye: SIMD3<Float>

        /// The area that the eye is in.
        let area: Int

        /// The clusters that can be seen from around the eye.
        let visible: ClusterSet

        /// The clusters that can be heard from the eye.
        let audible: ClusterSet
    }

    /// Returns the clusters that can be seen from close around a point (`SV_FatPVS`).
    ///
    /// - Parameter point: The point.
    /// - Returns: The clusters.
    private func visibleClusters(around point: SIMD3<Float>) -> ClusterSet {
        let map = scene.world.map
        let box = BoundingBox(from: point - Self.margin, to: point + Self.margin)
        var bytes: [UInt8] = []
        var known: Set<Int?> = []
        for leaf in map.leafs(touching: box, limit: Self.leafLimit).leafs {
            guard known.insert(map.leafs[leaf].cluster).inserted else { continue }
            let more = map.clusters(from: map.leafs[leaf].cluster, by: .sight).bytes
            if bytes.isEmpty { bytes = more } else { for index in more.indices { bytes[index] |= more[index] } }
        }
        return ClusterSet(bytes: bytes)
    }

    /// Returns whether a player is told of an entity.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - view: Where the player looks from.
    /// - Returns: `true` if so.
    private func isInView(_ number: EntityNumber, _ view: View) -> Bool {
        let entity = scene.world[number]
        let state = entity.state
        guard !entity.flags.contains(.hidden), state.isWorthBaseline || state.event != .none else { return false }
        if number == view.viewer { return true }
        // A door can lie in two areas.
        guard
            scene.areas.areConnected(view.area, entity.area)
                || (entity.secondArea != 0 && scene.areas.areConnected(view.area, entity.secondArea))
        else { return false }
        if state.renderFlags.contains(.beam) { return view.audible.contains(Int(entity.clusters[0])) }
        // id's comment says that sounds are heard from further away than things are seen, but his code used what can be
        // seen for both, so that a hum stopped at the corner (B-6.26). Something with a model still needs to be seen, or
        // a client would know what is behind the wall.
        let isOnlyHeard = state.model == .none && state.sound != .none
        guard touches(entity, scene.sendsAudible && isOnlyHeard ? view.audible : view.visible) else { return false }
        return state.model != .none || (view.eye - state.origin).length <= Self.hearingDistance
    }

    /// Returns whether an entity touches one of some clusters.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - clusters: The clusters.
    /// - Returns: `true` if it does.
    private func touches(_ entity: SharedEntity, _ clusters: ClusterSet) -> Bool {
        guard let count = entity.clusterCount else {
            return scene.world.map.isAnyLeaf(below: entity.topNode, in: clusters)
        }
        for index in 0..<count where clusters.contains(Int(entity.clusters[index])) { return true }
        return false
    }
}
