// SPDX-License-Identifier: GPL-2.0-or-later
// M_MoveFrame of id's game/g_monster.c, and what a monster without a function in monsterinfo_t does.
public import Quake2Foundation
public import Quake2Networking

extension Monster {
    // MARK: Moves

    /// Begins a move (`currentmove = &…`).
    ///
    /// The picture stays as it is; the next frame shows the move's first one.
    ///
    /// - Parameters:
    ///   - move: The move.
    ///   - number: The monster.
    ///   - world: The game's state.
    public static func begin(_ move: Move, by number: EntityNumber, world: inout GameWorld) {
        world[number].monster.move = MoveName(rawValue: move.rawValue)
    }

    /// Returns the move that a monster makes.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    /// - Returns: The move, or `nil` before the first one.
    public static func move(of number: EntityNumber, world: GameWorld) -> Move? {
        world[number].monster.move.flatMap { Move(rawValue: $0.rawValue) }
    }

    /// Shows the next picture of a monster's move and does what it asks for (`M_MoveFrame`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func showNextPicture(
        of number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world[number].nextThink = world.level.time(after: LevelState.frameTime)
        guard var pictures = move(of: number, world: world).map(pictures(of:)) else { return }
        let next = world[number].monster.nextFrame
        if next != 0, pictures.frames.contains(next) {
            engine[number].state.frame = next
            world[number].monster.nextFrame = 0
        } else {
            if engine[number].state.frame == pictures.frames.upperBound, let ending = pictures.ending {
                try perform(ending, by: number, world: &world, engine: &engine)
                // The ending probably began another move.
                guard let move = move(of: number, world: world), !engine[number].flags.contains(.deadMonster) else {
                    return
                }
                pictures = Self.pictures(of: move)
            }
            advance(number, within: pictures.frames, world: &world, engine: &engine)
        }
        let step = pictures.steps[Int(engine[number].state.frame - pictures.frames.lowerBound)]
        let holdsFrame = world[number].monster.flags.contains(.holdsFrame)
        let distance = holdsFrame ? 0 : step.distance * world[number].monster.scale
        try world.step(number, step.gait, by: distance, in: &engine)
        if engine[number].isInUse, let act = step.act {
            try perform(act, by: number, world: &world, engine: &engine)
        }
    }

    /// Goes on to the picture that follows, or to the first one after the last.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - frames: The pictures of its move.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func advance(
        _ number: EntityNumber, within frames: ClosedRange<UInt16>, world: inout GameWorld,
        engine: inout some GameEngine
    ) {
        let frame = engine[number].state.frame
        if !frames.contains(frame) {
            world[number].monster.flags.remove(.holdsFrame)
            engine[number].state.frame = frames.lowerBound
        } else if !world[number].monster.flags.contains(.holdsFrame) {
            engine[number].state.frame = frame == frames.upperBound ? frames.lowerBound : frame + 1
        }
    }

    // MARK: What a monster needn't do

    /// Does nothing, for a monster that isn't heard while it stands about.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing, for a monster that isn't heard while it walks about.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing, for a monster that can't attack from afar.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing, for a monster that can't hit.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing, for a monster that isn't heard when it sees its enemy.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing, for a monster that can't dodge.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - attacker: The player who fired.
    ///   - time: In how many seconds the shot is there.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: Nothing.
    public static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Decides as most monsters do whether to attack (`M_CheckAttack`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it attacks, and doesn't run on.
    /// - Throws: `EngineError` if the level can't go on.
    public static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        world.decideAttack(of: number, in: &engine)
    }
}
