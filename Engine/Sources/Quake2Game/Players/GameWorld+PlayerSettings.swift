// SPDX-License-Identifier: GPL-2.0-or-later
// ClientUserinfoChanged, ClientConnect and ClientDisconnect of id's game/p_client.c, and CheckNeedPass of g_main.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// What a player is called whose settings are damaged.
    private static let badSettings = "\\name\\badinfo\\skin\\male/grunt"

    /// How many characters of a player's name are kept.
    private static let nameLength = 15

    // MARK: Joining

    /// Decides whether a player may join, and gets the player's belongings ready (`ClientConnect`).
    ///
    /// - Parameters:
    ///   - player: The entity that the player gets.
    ///   - settings: What the player's machine says of the player. The reason for a refusal is put under `rejmsg`.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player may join.
    mutating func connect(
        _ player: EntityNumber, settings: inout InfoString, in engine: inout some GameEngine
    ) -> Bool {
        if let refusal = refusal(of: settings, in: engine) {
            // There may be no room left for the reason. The player is refused all the same.
            try? settings.set(refusal, forKey: "rejmsg")
            return false
        }
        engine[player].flags = []
        // Someone who is there already comes from a saved game.
        if !engine[player].isInUse {
            beginVisit(of: player)
            if !session.isAutosaved || self[player: player]?.belongings.weapon == nil {
                let fresh = freshBelongings()
                self[player: player]?.belongings = fresh
            }
        }
        takeOver(&settings, of: player, in: &engine)
        if session.maximumPlayers > 1 {
            engine.log("\(self[player: player]?.belongings.name ?? "") connected\n")
        }
        self[player: player]?.belongings.isConnected = true
        return true
    }

    /// Returns why a player may not join.
    ///
    /// - Parameters:
    ///   - settings: What the player's machine says of the player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The reason, or `nil` if the player may join.
    private func refusal(of settings: InfoString, in engine: borrowing some GameEngine) -> String? {
        let bansListed = Int32(truncatingLikeX86: Double(engine.value(of: "filterban"))) != 0
        if addressFilters.isRefused(settings["ip"] ?? "", bansListed: bansListed) { return "Banned." }
        let wish = settings["spectator"] ?? ""
        guard engine.isDeathmatch, !wish.isEmpty, wish != "0" else {
            let isRight = isPassword(settings["password"] ?? "", for: "password", in: engine)
            return isRight ? nil : "Password required or incorrect."
        }
        guard isPassword(wish, for: "spectator_password", in: engine) else {
            return "Spectator password required or incorrect."
        }
        let isFull = Float(watcherCount(in: engine)) >= engine.value(of: "maxspectators")
        return isFull ? "Server spectator limit is full." : nil
    }

    /// Returns whether a player knows a password.
    ///
    /// - Parameters:
    ///   - word: What the player says.
    ///   - name: The variable with the password. No password, or `none`, lets everyone in.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player may go on.
    func isPassword(_ word: String, for name: String, in engine: borrowing some GameEngine) -> Bool {
        let password = engine.variables[name]?.text ?? ""
        return password.isEmpty || password == "none" || password == word
    }

    /// Returns how many players watch, or want to.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The number.
    func watcherCount(in engine: borrowing some GameEngine) -> Int {
        var count = 0
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse else { continue }
            if self[player: player]?.belongings.wantsToWatch == true { count += 1 }
        }
        return count
    }

    /// Lets server browsers show whether a password is needed (`CheckNeedPass`).
    ///
    /// The variable `needpass` holds 1 if players need one, and 2 more if spectators do.
    ///
    /// - Parameter engine: What the game can ask of the server.
    func showNeededPasswords(in engine: inout some GameEngine) {
        var needed = 0
        for (name, bit) in [("password", 1), ("spectator_password", 2)] {
            let password = engine.variables[name]?.text ?? ""
            if !password.isEmpty, !password.isEqualIgnoringASCIICase(to: "none") { needed |= bit }
        }
        let text = String(needed)
        if engine.variables["needpass"]?.text != text { engine.variables.set("needpass", to: text) }
    }

    // MARK: Settings

    /// Takes over a player's name, looks, hand and field of view (`ClientUserinfoChanged`).
    ///
    /// - Parameters:
    ///   - settings: The settings, which are replaced if they are damaged.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func takeOver(
        _ settings: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) {
        if !settings.isValid { settings = InfoString(text: Self.badSettings) }
        guard var belongings = self[player: player]?.belongings else { return }
        belongings.name = (settings["name"] ?? "").cut(to: Self.nameLength)
        let wish = settings["spectator"] ?? ""
        belongings.wantsToWatch = engine.isDeathmatch && !wish.isEmpty && wish != "0"
        if let index = ConfigStringIndex.playerSkin(player.index - 1) {
            engine.setConfigString(index, to: "\(belongings.name)\\\(settings["skin"] ?? "")")
        }
        let newFieldOfView = fieldOfView(from: settings, in: engine)
        engine[player: player]?.state.fieldOfView = newFieldOfView
        if let hand = settings["hand"], !hand.isEmpty {
            belongings.hand = Handedness(setting: Int32(cText: hand))
        }
        belongings.userInfo = settings
        self[player: player]?.belongings = belongings
    }

    /// Returns how wide a player sees.
    ///
    /// - Parameters:
    ///   - settings: The player's settings.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The angle, from 1 to 160 degrees; or 90 if the player doesn't say, or the rules fix it.
    func fieldOfView(from settings: InfoString, in engine: borrowing some GameEngine) -> Float {
        if engine.isDeathmatch, engine.deathmatchRules.contains(.fixedFieldOfView) { return 90 }
        let angle = Int32(cText: settings["fov"] ?? "")
        return angle < 1 ? 90 : Float(min(angle, 160))
    }

    // MARK: Leaving

    /// Takes a player out of the level (`ClientDisconnect`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) {
        guard let name = self[player: player]?.belongings.name else { return }
        engine.broadcast("\(name) disconnected\n", level: .high)
        showArrival(.logout, of: player, in: &engine)
        engine.unlink(player)
        engine[player].state.model = .none
        engine[player].solidity = .none
        engine[player].isInUse = false
        self[player].className = "disconnected"
        self[player: player]?.belongings.isConnected = false
        if let index = ConfigStringIndex.playerSkin(player.index - 1) { engine.setConfigString(index, to: "") }
    }

    /// Shows everyone in sight that a player comes or goes.
    ///
    /// - Parameters:
    ///   - flash: How it looks.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    func showArrival(_ flash: PlayerFlash, of player: EntityNumber, in engine: inout some GameEngine) {
        let message = PlayerFlashMessage(entity: player, weapon: flash)
        engine.send(.playerFlash(message), to: .withinSight(of: engine[player].state.origin), isReliable: false)
    }
}
