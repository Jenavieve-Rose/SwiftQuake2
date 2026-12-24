// SPDX-License-Identifier: GPL-2.0-or-later
// What the pain, duck, dead and die functions of id's m_*.c have in common.
public import Quake2Foundation
public import Quake2Networking

/// The pieces into which a monster is torn.
///
/// ```swift
/// try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
/// ```
public struct MonsterPieces: Sendable {
    /// Some pieces of the same kind.
    ///
    /// ```swift
    /// let bones = MonsterPieces.Piece("bone", count: 2)
    /// ```
    public struct Piece: Sendable {
        /// The model's folder in `models/objects/gibs`.
        let name: String

        /// Of what they are.
        let kind: GibKind

        /// How many there are.
        let count: Int

        /// Creates some pieces.
        ///
        /// - Parameters:
        ///   - name: The model's folder in `models/objects/gibs`.
        ///   - kind: Of what they are.
        ///   - count: How many there are.
        public init(_ name: String, _ kind: GibKind = .organic, count: Int = 1) {
            self.name = name
            self.kind = kind
            self.count = count
        }

        /// The model's file.
        var model: String { "models/objects/gibs/\(name)/tris.md2" }
    }

    /// The pieces that fly off, in the order in which they do.
    let pieces: [Piece]

    /// What the monster itself becomes.
    let head: Piece

    /// Creates the pieces of a monster.
    ///
    /// - Parameters:
    ///   - pieces: The pieces that fly off, in the order in which they do.
    ///   - head: What the monster itself becomes.
    public init(_ pieces: [Piece], head: Piece) {
        self.pieces = pieces
        self.head = head
    }

    /// Two bones, four pieces of meat and a head, as of most monsters.
    public static let flesh = MonsterPieces(
        [Piece("bone", count: 2), Piece("sm_meat", count: 4)], head: Piece("head2"))
}

extension GameWorld {
    // MARK: Pain

    /// Shows the wounds of a monster that has lost more than half of its health.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    public func showWounds(of number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].health < self[number].maximumHealth / 2 { engine[number].state.skin = 1 }
    }

    /// Returns whether a monster feels pain now, and not again for three seconds.
    ///
    /// - Parameter number: The monster.
    /// - Returns: `false` if it has felt some a short while ago.
    public mutating func feelsPainNow(_ number: EntityNumber) -> Bool {
        guard level.time >= self[number].nextPain else { return false }
        self[number].nextPain = level.time + 3
        return true
    }

    // MARK: Ducking

    /// Lets a monster duck.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - time: For how many seconds it stays down, or `nil` if it has decided that already.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it was down already.
    @discardableResult
    public mutating func duck(
        _ number: EntityNumber, for time: Float? = 1, in engine: inout some GameEngine
    ) -> Bool {
        guard !self[number].monster.flags.contains(.isDucking) else { return false }
        self[number].monster.flags.insert(.isDucking)
        engine[number].box.maximum.z -= 32
        self[number].vulnerability = .hurt
        if let time { self[number].monster.pauseEnd = level.time + time }
        engine.link(number)
        return true
    }

    /// Lets a monster hold its picture until its pause is over.
    ///
    /// - Parameter number: The monster.
    public mutating func holdUntilPauseEnds(_ number: EntityNumber) {
        if level.time >= self[number].monster.pauseEnd {
            self[number].monster.flags.remove(.holdsFrame)
        } else {
            self[number].monster.flags.insert(.holdsFrame)
        }
    }

    /// Lets a monster that has ducked stand up.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    public mutating func standUp(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].monster.flags.remove(.isDucking)
        engine[number].box.maximum.z += 32
        self[number].vulnerability = .aimedAt
        engine.link(number)
    }

    // MARK: Death

    /// Lets a monster begin to die, unless it is dead already.
    ///
    /// - Parameter number: The monster.
    /// - Returns: `false` if it is dead already.
    public mutating func beginsToDie(_ number: EntityNumber) -> Bool {
        guard self[number].life != .dead else { return false }
        self[number].life = .dead
        self[number].vulnerability = .hurt
        return true
    }

    /// Lets a monster that has fallen lie still.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - box: The space that its body takes.
    ///   - engine: What the game can ask of the server.
    public mutating func lieDead(_ number: EntityNumber, box: BoundingBox, in engine: inout some GameEngine) {
        engine[number].box = box
        self[number].movement = .toss
        engine[number].flags.insert(.deadMonster)
        self[number].nextThink = 0
        engine.link(number)
    }

    /// Tears a monster to pieces.
    ///
    /// - Parameters:
    ///   - number: The monster, which itself becomes the last piece.
    ///   - pieces: The pieces.
    ///   - damage: How hard the hit was.
    ///   - attenuation: How fast the sound fades with the distance, or `nil` for no sound.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    public mutating func tearApart(
        _ number: EntityNumber, into pieces: MonsterPieces, damage: Int32, attenuation: Float? = 1,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        if let attenuation { engine.play("misc/udeath.wav", of: number, on: .voice, attenuation: attenuation) }
        for piece in pieces.pieces {
            for _ in 0..<piece.count {
                try throwGib(from: number, piece.model, damage: damage, piece.kind, in: &engine)
            }
        }
        throwHead(of: number, pieces.head.model, damage: damage, pieces.head.kind, in: &engine)
        self[number].life = .dead
    }
}
